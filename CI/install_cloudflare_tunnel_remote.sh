#!/usr/bin/env bash
set -euo pipefail

: "${CLOUDFLARE_TUNNEL_TOKEN_B64:?CLOUDFLARE_TUNNEL_TOKEN_B64 is required}"

export KUBECONFIG=/etc/kubernetes/admin.conf

NAMESPACE="cloudflare"
SECRET_NAME="cloudflared-tunnel-token"
MANIFEST="/opt/themepark/platform/cloudflare-tunnel/cloudflared.yaml"

if [ ! -f "$MANIFEST" ]; then
  echo "ERROR: Cloudflare Tunnel manifest not found: $MANIFEST"
  exit 1
fi

TUNNEL_TOKEN="$(printf '%s' "$CLOUDFLARE_TUNNEL_TOKEN_B64" | base64 -d)"

if [ -z "$TUNNEL_TOKEN" ]; then
  echo "ERROR: Decoded Cloudflare Tunnel token is empty."
  exit 1
fi

kubectl create namespace "$NAMESPACE" \
  --dry-run=client \
  -o yaml | kubectl apply -f -

kubectl -n "$NAMESPACE" create secret generic "$SECRET_NAME" \
  --from-literal=token="$TUNNEL_TOKEN" \
  --dry-run=client \
  -o yaml | kubectl apply -f -

unset TUNNEL_TOKEN

kubectl apply -f "$MANIFEST"

kubectl -n "$NAMESPACE" rollout status deployment/cloudflared --timeout=300s

kubectl -n "$NAMESPACE" get pods -o wide

echo
echo "Cloudflare Tunnel connector is running."
echo "Create a Cloudflare published application route to:"
echo "  http://frontend.online-boutique-prod.svc.cluster.local:80"