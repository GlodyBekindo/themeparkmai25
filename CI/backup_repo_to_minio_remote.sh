#!/usr/bin/env bash
set -euo pipefail

if [ -n "${MINIO_ROOT_PASSWORD_B64:-}" ]; then
  MINIO_ROOT_PASSWORD="$(printf '%s' "$MINIO_ROOT_PASSWORD_B64" | base64 -d)"
  export MINIO_ROOT_PASSWORD
fi

: "${MINIO_ROOT_USER:?MINIO_ROOT_USER is required}"
: "${MINIO_ROOT_PASSWORD:?MINIO_ROOT_PASSWORD is required}"
: "${MINIO_REPO_BUCKET:=themepark-repo-backups}"
: "${CI_COMMIT_SHORT_SHA:=manual}"
: "${CI_PIPELINE_ID:=manual}"

export KUBECONFIG=/etc/kubernetes/admin.conf
ARCHIVE_PATH="${1:?Usage: backup_repo_to_minio_remote.sh /tmp/archive.tar.gz}"

if [ ! -f "$ARCHIVE_PATH" ]; then
  echo "ERROR: archive not found on remote control-plane: $ARCHIVE_PATH"
  exit 1
fi

kubectl -n minio rollout status statefulset/minio --timeout=300s
MINIO_CLUSTER_IP="$(kubectl -n minio get svc minio -o jsonpath='{.spec.clusterIP}')"
if [ -z "$MINIO_CLUSTER_IP" ]; then
  echo "ERROR: unable to resolve MinIO ClusterIP."
  exit 1
fi

if ! command -v mc >/dev/null 2>&1; then
  echo "Installing MinIO client on control-plane..."
  curl -fsSL -o /tmp/mc https://dl.min.io/client/mc/release/linux-amd64/mc
  sudo install -m 0755 /tmp/mc /usr/local/bin/mc
fi

mc alias set themepark "http://${MINIO_CLUSTER_IP}:9000" "$MINIO_ROOT_USER" "$MINIO_ROOT_PASSWORD" >/dev/null
mc mb -p "themepark/${MINIO_REPO_BUCKET}" >/dev/null || true

OBJECT_KEY="repo/${CI_COMMIT_SHORT_SHA}/themepark-repo-${CI_PIPELINE_ID}.tar.gz"
mc cp "$ARCHIVE_PATH" "themepark/${MINIO_REPO_BUCKET}/${OBJECT_KEY}"
mc ls "themepark/${MINIO_REPO_BUCKET}/repo/${CI_COMMIT_SHORT_SHA}/"

echo "Repository backup uploaded to MinIO bucket ${MINIO_REPO_BUCKET}/${OBJECT_KEY}"