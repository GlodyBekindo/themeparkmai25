#!/usr/bin/env bash
set -euo pipefail

: "${CERT_MANAGER_VERSION:=v1.20.2}"

export KUBECONFIG=/etc/kubernetes/admin.conf
MANIFEST="/opt/themepark/platform/tls/local-ca.yaml"

if [ ! -f "$MANIFEST" ]; then
  echo "ERROR: TLS manifest not found: $MANIFEST"
  exit 1
fi

if ! command -v helm >/dev/null 2>&1; then
  echo "Installing Helm..."
  curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
fi

echo "Installing/upgrading cert-manager ${CERT_MANAGER_VERSION}..."
helm upgrade --install cert-manager oci://quay.io/jetstack/charts/cert-manager \
  --version "${CERT_MANAGER_VERSION}" \
  --namespace cert-manager \
  --create-namespace \
  --set crds.enabled=true \
  --wait \
  --timeout 10m

kubectl -n cert-manager rollout status deployment/cert-manager --timeout=300s
kubectl -n cert-manager rollout status deployment/cert-manager-webhook --timeout=300s
kubectl -n cert-manager rollout status deployment/cert-manager-cainjector --timeout=300s

kubectl apply -f "$MANIFEST"

kubectl wait --for=condition=Ready certificate/themepark-root-ca -n cert-manager --timeout=180s
kubectl get clusterissuer themepark-selfsigned themepark-local-ca

echo "Local CA is ready. Ingress TLS certificates can now be issued for *.themepark.local hosts."