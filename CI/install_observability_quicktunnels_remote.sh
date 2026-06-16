#!/usr/bin/env bash
set -euo pipefail

export KUBECONFIG=/etc/kubernetes/admin.conf

DEPLOY_ENV="${DEPLOY_ENV:-prod}"
APP_NAMESPACE="online-boutique-${DEPLOY_ENV}"
APP_SERVICE="${APP_SERVICE:-frontend}"
APP_PORT="${APP_PORT:-80}"
QUICKTUNNEL_NAMESPACE="${QUICKTUNNEL_NAMESPACE:-cloudflare-quick-tunnels}"
MONITORING_NAMESPACE="${MONITORING_NAMESPACE:-monitoring}"
MONITORING_RELEASE="${MONITORING_RELEASE:-monitoring}"
KUBE_PROMETHEUS_STACK_VERSION="${KUBE_PROMETHEUS_STACK_VERSION:-86.2.0}"
CLOUDFLARED_IMAGE="${CLOUDFLARED_IMAGE:-cloudflare/cloudflared:2026.5.2}"
EXPOSE_RAW_MONITORING="${EXPOSE_RAW_MONITORING:-false}"
OUTPUT_ENV="${OUTPUT_ENV:-/opt/themepark/quick-tunnel-urls.env}"
OUTPUT_TXT="${OUTPUT_TXT:-/opt/themepark/quick-tunnel-urls.txt}"
RUN_ID="${CI_PIPELINE_ID:-manual-$(date +%s)}"

mkdir -p "$(dirname "$OUTPUT_ENV")"
: >"$OUTPUT_ENV"
: >"$OUTPUT_TXT"

log() {
  printf '%s\n' "$*"
}

require_command() {
  if ! command -v "$1" >/dev/null 2>&1; then
    log "ERROR: required command not found on control-plane: $1"
    exit 1
  fi
}

install_helm_if_missing() {
  if command -v helm >/dev/null 2>&1; then
    return 0
  fi

  log "Helm missing on control-plane. Installing Helm..."
  curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
}

generate_password() {
  if command -v openssl >/dev/null 2>&1; then
    openssl rand -base64 32 | tr -dc 'A-Za-z0-9' | head -c 32
  else
    tr -dc 'A-Za-z0-9' </dev/urandom | head -c 32
  fi
}

require_command kubectl
install_helm_if_missing
require_command helm

log "Installing/upgrading kube-prometheus-stack ${KUBE_PROMETHEUS_STACK_VERSION}..."

kubectl create namespace "$MONITORING_NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -

if [ -n "${GRAFANA_ADMIN_PASSWORD_B64:-}" ]; then
  GRAFANA_ADMIN_PASSWORD="$(printf '%s' "$GRAFANA_ADMIN_PASSWORD_B64" | base64 -d)"
elif kubectl -n "$MONITORING_NAMESPACE" get secret "${MONITORING_RELEASE}-grafana" >/dev/null 2>&1; then
  GRAFANA_ADMIN_PASSWORD="$(kubectl -n "$MONITORING_NAMESPACE" get secret "${MONITORING_RELEASE}-grafana" -o jsonpath='{.data.admin-password}' | base64 -d)"
else
  GRAFANA_ADMIN_PASSWORD="$(generate_password)"
fi

if [ -z "$GRAFANA_ADMIN_PASSWORD" ]; then
  log "ERROR: Grafana admin password is empty."
  exit 1
fi

cat >/tmp/themepark-kube-prometheus-stack-values.yaml <<EOF_VALUES
grafana:
  enabled: true
  adminUser: admin
  adminPassword: "${GRAFANA_ADMIN_PASSWORD}"
  service:
    type: ClusterIP
  defaultDashboardsEnabled: true
  sidecar:
    dashboards:
      enabled: true
    datasources:
      enabled: true

prometheus:
  enabled: true
  service:
    type: ClusterIP
  prometheusSpec:
    retention: 2d
    resources:
      requests:
        cpu: 200m
        memory: 512Mi
      limits:
        cpu: "1"
        memory: 1Gi

alertmanager:
  enabled: true
  service:
    type: ClusterIP
  alertmanagerSpec:
    resources:
      requests:
        cpu: 50m
        memory: 128Mi
      limits:
        cpu: 250m
        memory: 256Mi

kubeStateMetrics:
  enabled: true

nodeExporter:
  enabled: true
EOF_VALUES

helm repo add prometheus-community https://prometheus-community.github.io/helm-charts >/dev/null 2>&1 || true
helm repo update

helm upgrade --install "$MONITORING_RELEASE" prometheus-community/kube-prometheus-stack \
  --version "$KUBE_PROMETHEUS_STACK_VERSION" \
  --namespace "$MONITORING_NAMESPACE" \
  --create-namespace \
  -f /tmp/themepark-kube-prometheus-stack-values.yaml \
  --wait \
  --timeout 15m

kubectl -n "$MONITORING_NAMESPACE" rollout status deployment/${MONITORING_RELEASE}-grafana --timeout=300s
kubectl -n "$MONITORING_NAMESPACE" get pods -o wide

kubectl create namespace "$QUICKTUNNEL_NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -

write_env() {
  local key="$1"
  local value="$2"
  printf '%s=%s\n' "$key" "$value" >>"$OUTPUT_ENV"
}

write_txt() {
  printf '%s\n' "$*" >>"$OUTPUT_TXT"
}

wait_for_quick_url() {
  local pod_name="$1"
  local url=""

  for _ in $(seq 1 36); do
    url="$(
      (
        kubectl -n "$QUICKTUNNEL_NAMESPACE" logs "pod/${pod_name}" -c cloudflared --tail=300 2>/dev/null || true
      ) | grep -Eo 'https://[-a-zA-Z0-9]+\.trycloudflare\.com' | tail -n 1
    )"

    if [ -n "$url" ]; then
      printf '%s' "$url"
      return 0
    fi

    sleep 5
  done

  return 1
}

deploy_quick_tunnel() {
  local tunnel_name="$1"
  local display_name="$2"
  local target_url="$3"
  local env_key="$4"

  local deployment_name="quick-${tunnel_name}"
  local metrics_service_name="${deployment_name}-metrics"

  log "Creating Quick Tunnel for ${display_name}: ${target_url}"
  log "Forcing fresh Quick Tunnel for ${display_name} with run id: ${RUN_ID}"

  kubectl -n "$QUICKTUNNEL_NAMESPACE" delete deployment "$deployment_name" --ignore-not-found --wait=true || true
  kubectl -n "$QUICKTUNNEL_NAMESPACE" delete pod -l "app.kubernetes.io/instance=${deployment_name}" --ignore-not-found --wait=true || true
  cat >/tmp/${deployment_name}.yaml <<EOF_TUNNEL
apiVersion: apps/v1
kind: Deployment
metadata:
  name: ${deployment_name}
  namespace: ${QUICKTUNNEL_NAMESPACE}
  labels:
    app.kubernetes.io/name: cloudflared-quick-tunnel
    app.kubernetes.io/instance: ${deployment_name}
    app.kubernetes.io/part-of: themepark
spec:
  replicas: 1
  selector:
    matchLabels:
      app.kubernetes.io/instance: ${deployment_name}
  template:
    metadata:
      annotations:
        themepark.io/quick-tunnel-run-id: "${RUN_ID}"
      labels:
        app.kubernetes.io/name: cloudflared-quick-tunnel
        app.kubernetes.io/instance: ${deployment_name}
        app.kubernetes.io/part-of: themepark
    spec:
      automountServiceAccountToken: false
      securityContext:
        runAsNonRoot: true
        runAsUser: 65532
        runAsGroup: 65532
        seccompProfile:
          type: RuntimeDefault
      containers:
        - name: cloudflared
          image: ${CLOUDFLARED_IMAGE}
          imagePullPolicy: IfNotPresent
          command:
            - cloudflared
            - tunnel
            - --no-autoupdate
            - --loglevel
            - info
            - --metrics
            - 0.0.0.0:2000
            - --url
            - ${target_url}
          ports:
            - name: metrics
              containerPort: 2000
              protocol: TCP
          resources:
            requests:
              cpu: 25m
              memory: 64Mi
            limits:
              cpu: 250m
              memory: 256Mi
          securityContext:
            allowPrivilegeEscalation: false
            capabilities:
              drop:
                - ALL
---
apiVersion: v1
kind: Service
metadata:
  name: ${metrics_service_name}
  namespace: ${QUICKTUNNEL_NAMESPACE}
  labels:
    app.kubernetes.io/name: cloudflared-quick-tunnel
    app.kubernetes.io/instance: ${deployment_name}
    app.kubernetes.io/part-of: themepark
spec:
  type: ClusterIP
  selector:
    app.kubernetes.io/instance: ${deployment_name}
  ports:
    - name: metrics
      port: 2000
      targetPort: metrics
      protocol: TCP
EOF_TUNNEL

  kubectl apply -f /tmp/${deployment_name}.yaml

  if kubectl get crd servicemonitors.monitoring.coreos.com >/dev/null 2>&1; then
    cat >/tmp/${deployment_name}-servicemonitor.yaml <<EOF_SM
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: ${metrics_service_name}
  namespace: ${QUICKTUNNEL_NAMESPACE}
  labels:
    release: ${MONITORING_RELEASE}
    app.kubernetes.io/name: cloudflared-quick-tunnel
    app.kubernetes.io/instance: ${deployment_name}
    app.kubernetes.io/part-of: themepark
spec:
  selector:
    matchLabels:
      app.kubernetes.io/instance: ${deployment_name}
  namespaceSelector:
    matchNames:
      - ${QUICKTUNNEL_NAMESPACE}
  endpoints:
    - port: metrics
      path: /metrics
      interval: 30s
EOF_SM
    kubectl apply -f /tmp/${deployment_name}-servicemonitor.yaml
  fi

  kubectl -n "$QUICKTUNNEL_NAMESPACE" rollout restart deployment/${deployment_name} >/dev/null 2>&1 || true
  kubectl -n "$QUICKTUNNEL_NAMESPACE" rollout status deployment/${deployment_name} --timeout=180s

  kubectl -n "$QUICKTUNNEL_NAMESPACE" rollout status deployment/${deployment_name} --timeout=180s

  local pod_name=""
  pod_name="$(
    kubectl -n "$QUICKTUNNEL_NAMESPACE" get pods \
      -l "app.kubernetes.io/instance=${deployment_name}" \
      -o jsonpath='{range .items[*]}{.metadata.creationTimestamp}{" "}{.metadata.name}{"\n"}{end}' \
      | sort \
      | tail -n 1 \
      | awk '{print $2}'
  )"

  if [ -z "$pod_name" ]; then
    log "ERROR: no fresh Quick Tunnel pod found for ${deployment_name}."
    kubectl -n "$QUICKTUNNEL_NAMESPACE" get pods -l "app.kubernetes.io/instance=${deployment_name}" -o wide || true
    exit 1
  fi

  log "Fresh Quick Tunnel pod for ${display_name}: ${pod_name}"

  kubectl -n "$QUICKTUNNEL_NAMESPACE" wait --for=condition=Ready "pod/${pod_name}" --timeout=180s

  local public_url=""
  if ! public_url="$(wait_for_quick_url "$pod_name")"; then
    log "ERROR: Quick Tunnel URL not found in logs for fresh pod ${pod_name}."
    kubectl -n "$QUICKTUNNEL_NAMESPACE" logs "pod/${pod_name}" -c cloudflared --tail=300 || true
    exit 1
  fi

  write_env "$env_key" "$public_url"
  write_txt "${display_name}: ${public_url}"
  log "${display_name}: ${public_url}"
}

if ! kubectl -n "$APP_NAMESPACE" get svc "$APP_SERVICE" >/dev/null 2>&1; then
  log "ERROR: application service not found: ${APP_NAMESPACE}/${APP_SERVICE}"
  exit 1
fi

deploy_quick_tunnel \
  "app-${DEPLOY_ENV}" \
  "Application ${DEPLOY_ENV}" \
  "http://${APP_SERVICE}.${APP_NAMESPACE}.svc.cluster.local:${APP_PORT}" \
  "APP_URL"

if kubectl -n "$MONITORING_NAMESPACE" get svc "${MONITORING_RELEASE}-grafana" >/dev/null 2>&1; then
  deploy_quick_tunnel \
    "grafana" \
    "Grafana" \
    "http://${MONITORING_RELEASE}-grafana.${MONITORING_NAMESPACE}.svc.cluster.local:80" \
    "GRAFANA_URL"
fi

if kubectl -n minio get svc minio >/dev/null 2>&1; then
  deploy_quick_tunnel \
    "minio-console" \
    "MinIO console" \
    "http://minio.minio.svc.cluster.local:9001" \
    "MINIO_CONSOLE_URL"
else
  write_txt "MinIO console: skipped because service minio/minio was not found."
fi

if [ "$EXPOSE_RAW_MONITORING" = "true" ]; then
  if kubectl -n "$MONITORING_NAMESPACE" get svc "${MONITORING_RELEASE}-kube-prometheus-prometheus" >/dev/null 2>&1; then
    deploy_quick_tunnel \
      "prometheus" \
      "Prometheus" \
      "http://${MONITORING_RELEASE}-kube-prometheus-prometheus.${MONITORING_NAMESPACE}.svc.cluster.local:9090" \
      "PROMETHEUS_URL"
  fi

  if kubectl -n "$MONITORING_NAMESPACE" get svc "${MONITORING_RELEASE}-kube-prometheus-alertmanager" >/dev/null 2>&1; then
    deploy_quick_tunnel \
      "alertmanager" \
      "Alertmanager" \
      "http://${MONITORING_RELEASE}-kube-prometheus-alertmanager.${MONITORING_NAMESPACE}.svc.cluster.local:9093" \
      "ALERTMANAGER_URL"
  fi
else
  write_txt "Prometheus: running inside the cluster and connected to Grafana; public raw URL disabled by default."
  write_txt "Alertmanager: running inside the cluster; public raw URL disabled by default."
fi

write_env "GRAFANA_USER" "admin"
write_txt "Grafana login: admin"
write_txt "Grafana password: ${GRAFANA_ADMIN_PASSWORD}"
write_txt "Quick Tunnel namespace: ${QUICKTUNNEL_NAMESPACE}"
write_txt "Monitoring namespace: ${MONITORING_NAMESPACE}"
write_txt "Cloudflared image: ${CLOUDFLARED_IMAGE}"
write_txt "kube-prometheus-stack version: ${KUBE_PROMETHEUS_STACK_VERSION}"

log
log "Quick Tunnel URLs written to: ${OUTPUT_TXT}"
cat "$OUTPUT_TXT"