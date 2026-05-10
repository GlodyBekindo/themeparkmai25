#!/usr/bin/env bash
set -euo pipefail

DEPLOY_ENV="${DEPLOY_ENV:?DEPLOY_ENV is required: dev or prod}"
NAMESPACE="online-boutique-${DEPLOY_ENV}"
RELEASE="online-boutique-${DEPLOY_ENV}"
APP_DIR="/opt/themepark/online-boutique"
VALUES_DIR="/opt/themepark/online-boutique-values"
VALUES_FILE="${VALUES_DIR}/values-${DEPLOY_ENV}.yaml"
INGRESS_FILE="${VALUES_DIR}/ingress-${DEPLOY_ENV}.yaml"

: "${CI_REGISTRY:?CI_REGISTRY is required}"
: "${CI_REGISTRY_USER:?CI_REGISTRY_USER is required}"
: "${REGISTRY_PASSWORD_B64:?REGISTRY_PASSWORD_B64 is required}"
: "${CI_REGISTRY_IMAGE:?CI_REGISTRY_IMAGE is required}"
: "${CI_COMMIT_SHORT_SHA:?CI_COMMIT_SHORT_SHA is required}"

REGISTRY_PASSWORD="$(printf '%s' "$REGISTRY_PASSWORD_B64" | base64 -d)"

export KUBECONFIG=/etc/kubernetes/admin.conf

kubectl create namespace "$NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -

kubectl -n "$NAMESPACE" create secret docker-registry gitlab-registry \
  --docker-server="$CI_REGISTRY" \
  --docker-username="$CI_REGISTRY_USER" \
  --docker-password="$REGISTRY_PASSWORD" \
  --docker-email="ci@example.invalid" \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl -n "$NAMESPACE" patch serviceaccount default \
  -p '{"imagePullSecrets":[{"name":"gitlab-registry"}]}'

helm upgrade --install "$RELEASE" "${APP_DIR}/helm-chart" \
  --namespace "$NAMESPACE" \
  --values "$VALUES_FILE" \
  --set images.repository="$CI_REGISTRY_IMAGE" \
  --set images.tag="$CI_COMMIT_SHORT_SHA" \
  --wait \
  --timeout 15m

kubectl apply -f "$INGRESS_FILE"

kubectl rollout status deployment/frontend -n "$NAMESPACE" --timeout=300s
kubectl get pods -n "$NAMESPACE" -o wide
kubectl get svc -n "$NAMESPACE"
kubectl get ingress -n "$NAMESPACE"
