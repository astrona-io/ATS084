#!/usr/bin/env bash
# Reference solution. Run only by `astrona test`.
set -euo pipefail
context="${ASTRONA_KUBE_CONTEXT:-kind-astro-ats-084-lab-020-cap}"
if [[ "$(kubectl config current-context)" != "$context" ]]; then
  printf 'Refusing to operate on another Kubernetes context\n' >&2
  exit 1
fi
solution_directory="$(cd "$(dirname "$0")" && pwd)"
kubectl apply -f "$solution_directory/service-probe.yaml"
kubectl apply -f "$solution_directory/service-probe-node.yaml"
for _ in $(seq 1 30); do
  READY_ENDPOINTS="$(kubectl -n starfleet-084-020-cap get endpointslices -l kubernetes.io/service-name=probe -o jsonpath='{range .items[*].endpoints[?(@.conditions.ready==true)]}{.addresses[0]}{"\n"}{end}' | grep -c . || true)"
  [ "$READY_ENDPOINTS" = "2" ] && break
  sleep 2
done
KUBE_PROXY_PODS="$(kubectl -n kube-system get pods -l k8s-app=kube-proxy --no-headers 2>/dev/null | wc -l | tr -d ' ')"
CILIUM_AGENTS_READY="$(kubectl -n kube-system get daemonset cilium -o jsonpath='{.status.numberReady}')"
PROBE_CLUSTER_IP="$(kubectl -n starfleet-084-020-cap get service probe -o jsonpath='{.spec.clusterIP}')"
kubectl -n starfleet-084-020-cap create configmap datapath-report \
  --from-literal=kube-proxy-pods="$KUBE_PROXY_PODS" \
  --from-literal=cilium-agents-ready="$CILIUM_AGENTS_READY" \
  --from-literal=probe-cluster-ip="$PROBE_CLUSTER_IP" \
  --from-literal=probe-endpoints="$READY_ENDPOINTS" \
  --dry-run=client -o yaml | kubectl apply -f -
