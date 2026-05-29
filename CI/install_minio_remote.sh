#!/usr/bin/env bash
set -euo pipefail

if [ -n "${MINIO_ROOT_PASSWORD_B64:-}" ]; then
  MINIO_ROOT_PASSWORD="$(printf '%s' "$MINIO_ROOT_PASSWORD_B64" | base64 -d)"
  export MINIO_ROOT_PASSWORD
fi

: "${MINIO_ROOT_USER:?MINIO_ROOT_USER is required}"
: "${MINIO_ROOT_PASSWORD:?MINIO_ROOT_PASSWORD is required}"
: "${MINIO_REPO_BUCKET:=themepark-repo-backups}"
: "${VELERO_BUCKET:=themepark-velero}"

export KUBECONFIG=/etc/kubernetes/admin.conf
MANIFEST="/opt/themepark/platform/minio/minio.yaml"

if [ ! -f "$MANIFEST" ]; then
  echo "ERROR: MinIO manifest not found: $MANIFEST"
  exit 1
fi

echo "Selecting a Kubernetes node for MinIO hostPath storage..."
MINIO_NODE="$(kubectl get nodes --no-headers | awk '$3 !~ /control-plane|master/ {print $1; exit}')"
if [ -z "$MINIO_NODE" ]; then
  MINIO_NODE="$(kubectl get nodes --no-headers | awk 'NR==1 {print $1}')"
fi
if [ -z "$MINIO_NODE" ]; then
  echo "ERROR: no Kubernetes node found."
  exit 1
fi

echo "MinIO storage node: ${MINIO_NODE}"
kubectl label node "$MINIO_NODE" themepark.io/minio-storage=true --overwrite

kubectl create namespace minio --dry-run=client -o yaml | kubectl apply -f -

kubectl -n minio create secret generic minio-root-credentials \
  --from-literal=root-user="$MINIO_ROOT_USER" \
  --from-literal=root-password="$MINIO_ROOT_PASSWORD" \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl apply -f "$MANIFEST"
kubectl -n minio rollout status statefulset/minio --timeout=300s

cat >/tmp/minio-buckets-job.yaml <<EOF_JOB
apiVersion: batch/v1
kind: Job
metadata:
  name: minio-create-buckets-${CI_PIPELINE_ID:-manual}
  namespace: minio
spec:
  ttlSecondsAfterFinished: 120
  backoffLimit: 3
  template:
    spec:
      restartPolicy: OnFailure
      containers:
        - name: mc
          image: quay.io/minio/mc:RELEASE.2025-08-13T08-35-41Z
          env:
            - name: MINIO_ROOT_USER
              valueFrom:
                secretKeyRef:
                  name: minio-root-credentials
                  key: root-user
            - name: MINIO_ROOT_PASSWORD
              valueFrom:
                secretKeyRef:
                  name: minio-root-credentials
                  key: root-password
            - name: MINIO_REPO_BUCKET
              value: "${MINIO_REPO_BUCKET}"
            - name: VELERO_BUCKET
              value: "${VELERO_BUCKET}"
          command:
            - /bin/sh
            - -ec
            - |
              mc alias set themepark http://minio.minio.svc.cluster.local:9000 "$MINIO_ROOT_USER" "$MINIO_ROOT_PASSWORD"
              mc mb -p "themepark/${MINIO_REPO_BUCKET}" || true
              mc mb -p "themepark/${VELERO_BUCKET}" || true
              mc ls themepark
EOF_JOB

kubectl delete job -n minio "minio-create-buckets-${CI_PIPELINE_ID:-manual}" --ignore-not-found=true
kubectl apply -f /tmp/minio-buckets-job.yaml
kubectl -n minio wait --for=condition=complete "job/minio-create-buckets-${CI_PIPELINE_ID:-manual}" --timeout=180s
kubectl -n minio logs "job/minio-create-buckets-${CI_PIPELINE_ID:-manual}"

echo "MinIO is ready. Service: http://minio.minio.svc.cluster.local:9000"