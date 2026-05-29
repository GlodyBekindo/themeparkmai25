#!/usr/bin/env bash
set -euo pipefail

if [ -n "${MINIO_ROOT_PASSWORD_B64:-}" ]; then
  MINIO_ROOT_PASSWORD="$(printf '%s' "$MINIO_ROOT_PASSWORD_B64" | base64 -d)"
  export MINIO_ROOT_PASSWORD
fi

: "${MINIO_ROOT_USER:?MINIO_ROOT_USER is required}"
: "${MINIO_ROOT_PASSWORD:?MINIO_ROOT_PASSWORD is required}"
: "${VELERO_BUCKET:=themepark-velero}"
: "${VELERO_VERSION:=v1.18.0}"
: "${VELERO_AWS_PLUGIN_VERSION:=v1.14.0}"
: "${VELERO_DAILY_SCHEDULE:=0 2 * * *}"
: "${VELERO_TTL:=168h0m0s}"

export KUBECONFIG=/etc/kubernetes/admin.conf

if ! kubectl -n minio get svc minio >/dev/null 2>&1; then
  echo "ERROR: MinIO service not found. Run platform:minio first."
  exit 1
fi

kubectl -n minio rollout status statefulset/minio --timeout=300s

install_velero_cli() {
  local current=""
  local version_without_v=""
  local archive_name=""
  local extracted_dir=""
  local download_url=""
  local tmpdir=""

  version_without_v="${VELERO_VERSION#v}"
  archive_name="velero-${VELERO_VERSION}-linux-amd64.tar.gz"
  extracted_dir="velero-${VELERO_VERSION}-linux-amd64"
  download_url="https://github.com/velero-io/velero/releases/download/${VELERO_VERSION}/${archive_name}"

  if command -v velero >/dev/null 2>&1; then
    current="$(velero version --client-only 2>/dev/null | awk '/Version:/ {print $2; exit}' || true)"
  fi

  if [ "$current" = "$VELERO_VERSION" ]; then
    echo "Velero CLI ${VELERO_VERSION} already installed."
    return
  fi

  echo "Installing Velero CLI ${VELERO_VERSION}..."
  echo "Download URL: ${download_url}"

  tmpdir="$(mktemp -d)"

  curl -fL --retry 3 --retry-delay 5 -o "${tmpdir}/${archive_name}" "${download_url}"

  tar -xzf "${tmpdir}/${archive_name}" -C "$tmpdir"

  if [ ! -x "${tmpdir}/${extracted_dir}/velero" ]; then
    echo "ERROR: Velero binary not found after extraction."
    echo "Expected path: ${tmpdir}/${extracted_dir}/velero"
    echo "Archive content:"
    tar -tzf "${tmpdir}/${archive_name}" || true
    rm -rf "$tmpdir"
    exit 1
  fi

  sudo install -m 0755 "${tmpdir}/${extracted_dir}/velero" /usr/local/bin/velero
  rm -rf "$tmpdir"

  velero version --client-only
}

install_velero_cli

cat >/tmp/velero-credentials <<EOF_CREDS
[default]
aws_access_key_id=${MINIO_ROOT_USER}
aws_secret_access_key=${MINIO_ROOT_PASSWORD}
EOF_CREDS

chmod 600 /tmp/velero-credentials

echo "Installing/updating Velero server with MinIO S3 backend..."

velero install \
  --namespace velero \
  --provider aws \
  --plugins "velero/velero-plugin-for-aws:${VELERO_AWS_PLUGIN_VERSION}" \
  --bucket "${VELERO_BUCKET}" \
  --secret-file /tmp/velero-credentials \
  --backup-location-config "region=minio,s3ForcePathStyle=true,s3Url=http://minio.minio.svc.cluster.local:9000" \
  --use-volume-snapshots=false \
  --use-node-agent \
  --default-volumes-to-fs-backup \
  --wait \
  --dry-run -o yaml | kubectl apply -f -

kubectl -n velero rollout status deployment/velero --timeout=300s
kubectl -n velero rollout status daemonset/node-agent --timeout=300s

if velero schedule get themepark-daily >/dev/null 2>&1; then
  velero schedule delete themepark-daily --confirm
fi

velero schedule create themepark-daily \
  --schedule "${VELERO_DAILY_SCHEDULE}" \
  --ttl "${VELERO_TTL}" \
  --exclude-namespaces kube-system,kube-public,kube-node-lease,velero,minio \
  --snapshot-volumes=false \
  --default-volumes-to-fs-backup

INITIAL_BACKUP="themepark-bootstrap-${CI_PIPELINE_ID:-manual}"

if ! velero backup get "$INITIAL_BACKUP" >/dev/null 2>&1; then
  velero backup create "$INITIAL_BACKUP" --from-schedule themepark-daily --wait
fi

velero backup get
velero backup-location get

echo "Velero is ready. Scheduled backup: themepark-daily."