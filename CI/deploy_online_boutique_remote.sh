#!/usr/bin/env bash
set -euo pipefail

DEPLOY_ENV="${DEPLOY_ENV:?DEPLOY_ENV is required: dev or prod}"
NAMESPACE="online-boutique-${DEPLOY_ENV}"
RELEASE="online-boutique-${DEPLOY_ENV}"

APP_DIR="/opt/themepark/online-boutique"
CHART_DIR="${APP_DIR}/helm-chart"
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

dump_debug() {
  local exit_code="$?"

  echo
  echo "==================== DEPLOY DEBUG START ===================="
  echo "Release: ${RELEASE}"
  echo "Namespace: ${NAMESPACE}"
  echo "Chart dir: ${CHART_DIR}"
  echo "Values file: ${VALUES_FILE}"
  echo "Image repository: ${CI_REGISTRY_IMAGE}"
  echo "Image tag: ${CI_COMMIT_SHORT_SHA}"
  echo

  echo "---- Cluster nodes ----"
  kubectl get nodes -o wide || true
  echo

  echo "---- Namespace resources ----"
  kubectl -n "$NAMESPACE" get all -o wide || true
  echo

  echo "---- Pods ----"
  kubectl -n "$NAMESPACE" get pods -o wide || true
  echo

  echo "---- Deployments ----"
  kubectl -n "$NAMESPACE" get deployments -o wide || true
  echo

  echo "---- Services ----"
  kubectl -n "$NAMESPACE" get svc -o wide || true
  echo

  echo "---- Ingress ----"
  kubectl -n "$NAMESPACE" get ingress -o wide || true
  echo

  echo "---- Helm status ----"
  helm status "$RELEASE" -n "$NAMESPACE" || true
  echo

  echo "---- Recent namespace events ----"
  kubectl -n "$NAMESPACE" get events --sort-by=.lastTimestamp | tail -80 || true
  echo

  echo "---- Describe non-ready pods ----"
  for pod in $(kubectl -n "$NAMESPACE" get pods --no-headers 2>/dev/null | awk '$2 !~ /^([0-9]+)\/\1$/ || $3 != "Running" {print $1}'); do
    echo
    echo "##### DESCRIBE POD: ${pod} #####"
    kubectl -n "$NAMESPACE" describe pod "$pod" || true

    echo
    echo "##### LOGS POD: ${pod} #####"
    kubectl -n "$NAMESPACE" logs "$pod" --all-containers --tail=120 || true

    echo
    echo "##### PREVIOUS LOGS POD: ${pod} #####"
    kubectl -n "$NAMESPACE" logs "$pod" --all-containers --previous --tail=120 || true
  done

  echo
  echo "===================== DEPLOY DEBUG END ====================="
  exit "$exit_code"
}

trap dump_debug ERR

echo "Checking deployment inputs..."

if [ ! -d "$CHART_DIR" ]; then
  echo "ERROR: Helm chart directory not found: $CHART_DIR"
  echo "Remote app directory content:"
  find "$APP_DIR" -maxdepth 3 -type f | sort | sed -n '1,200p' || true
  exit 1
fi

if [ ! -f "$VALUES_FILE" ]; then
  echo "ERROR: values file not found: $VALUES_FILE"
  echo "Values directory content:"
  find "$VALUES_DIR" -maxdepth 2 -type f | sort || true
  exit 1
fi

if [ ! -f "$INGRESS_FILE" ]; then
  echo "ERROR: ingress file not found: $INGRESS_FILE"
  echo "Values directory content:"
  find "$VALUES_DIR" -maxdepth 2 -type f | sort || true
  exit 1
fi

echo "Creating namespace and registry secret..."

kubectl create namespace "$NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -

kubectl -n "$NAMESPACE" create secret docker-registry gitlab-registry \
  --docker-server="$CI_REGISTRY" \
  --docker-username="$CI_REGISTRY_USER" \
  --docker-password="$REGISTRY_PASSWORD" \
  --docker-email="ci@example.invalid" \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl -n "$NAMESPACE" patch serviceaccount default \
  -p '{"imagePullSecrets":[{"name":"gitlab-registry"}]}'

echo "Current cluster status before Helm deploy..."
kubectl get nodes -o wide
kubectl -n "$NAMESPACE" get all -o wide || true

echo "Rendering Helm manifests for validation..."
helm template "$RELEASE" "$CHART_DIR" \
  --namespace "$NAMESPACE" \
  --values "$VALUES_FILE" \
  --set images.repository="$CI_REGISTRY_IMAGE" \
  --set images.tag="$CI_COMMIT_SHORT_SHA" \
  >/tmp/online-boutique-rendered.yaml

echo "Rendered Kubernetes objects:"
grep -E '^(kind:|  name:|  namespace:)' /tmp/online-boutique-rendered.yaml | head -120 || true

echo "Deploying Online Boutique with Helm..."

helm upgrade --install "$RELEASE" "$CHART_DIR" \
  --namespace "$NAMESPACE" \
  --values "$VALUES_FILE" \
  --set images.repository="$CI_REGISTRY_IMAGE" \
  --set images.tag="$CI_COMMIT_SHORT_SHA" \
  --wait \
  --timeout 30m \
  --debug

echo "Applying ingress..."
kubectl apply -f "$INGRESS_FILE"

echo "Waiting for frontend rollout..."
kubectl rollout status deployment/frontend -n "$NAMESPACE" --timeout=600s

echo "Final deployment status..."
kubectl get pods -n "$NAMESPACE" -o wide
kubectl get svc -n "$NAMESPACE" -o wide
kubectl get ingress -n "$NAMESPACE" -o wide