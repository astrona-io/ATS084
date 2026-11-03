#!/usr/bin/env bash
# Creates the starting state. UNTESTED: static checks only.
set -euo pipefail
if [[ "$(kubectl config current-context)" != "kind-astro-ats-084-lab-060-cap" ]]; then
  printf 'Refusing to operate on another Kubernetes context\n' >&2
  exit 1
fi
bootstrap_directory="$(cd "$(dirname "$0")" && pwd)"
kubectl wait --for=condition=Ready nodes --all --timeout=180s
bash "$bootstrap_directory/install-gateway.sh"
kubectl apply -f "$bootstrap_directory/manifests/start.yaml"
for _ in $(seq 1 60); do
  [ "$(kubectl -n starfleet get gateway edge -o jsonpath='{.status.conditions[?(@.type=="Accepted")].status}' 2>/dev/null)" = "True" ] && break
  sleep 3
done
for _ in $(seq 1 60); do
  kubectl -n envoy-gateway-system get deployment -l gateway.envoyproxy.io/owning-gateway-name=edge,gateway.envoyproxy.io/owning-gateway-namespace=starfleet -o name 2>/dev/null | grep -q . && break
  sleep 3
done
kubectl -n envoy-gateway-system wait --for=condition=Available deployment -l gateway.envoyproxy.io/owning-gateway-name=edge,gateway.envoyproxy.io/owning-gateway-namespace=starfleet --timeout=180s
kubectl -n starfleet rollout status deployment/catalog-stable --timeout=180s
kubectl -n starfleet rollout status deployment/catalog-canary --timeout=180s
kubectl -n starfleet wait --for=condition=Ready pod/shuttle --timeout=120s
