#!/usr/bin/env bash
set -euo pipefail
context="${ASTRONA_KUBE_CONTEXT:-kind-astro-ats-084-lab-060-02-02}"
if [[ "$(kubectl config current-context)" != "$context" ]]; then
  printf 'Refusing to operate on another Kubernetes context\n' >&2
  exit 1
fi
bootstrap_directory="$(cd "$(dirname "$0")" && pwd)"
proxy_labels="gateway.envoyproxy.io/owning-gateway-name=edge,gateway.envoyproxy.io/owning-gateway-namespace=starfleet-084-060-02-02"
kubectl wait --for=condition=Ready nodes --all --timeout=180s
bash "$bootstrap_directory/install-gateway.sh"
kubectl apply -f "$bootstrap_directory/manifests/start.yaml"
kubectl -n starfleet-084-060-02-02 wait --for=condition=Accepted gateway/edge --timeout=180s
for _ in $(seq 1 60); do
  kubectl -n envoy-gateway-system get deployment -l "$proxy_labels" -o name 2>/dev/null | grep -q . && break
  sleep 3
done
kubectl -n envoy-gateway-system wait --for=condition=Available deployment -l "$proxy_labels" --timeout=180s
kubectl -n starfleet-084-060-02-02 rollout status deployment/catalog-stable --timeout=180s
kubectl -n starfleet-084-060-02-02 rollout status deployment/catalog-canary --timeout=180s
kubectl -n starfleet-084-060-02-02 wait --for=condition=Ready pod/shuttle --timeout=120s
