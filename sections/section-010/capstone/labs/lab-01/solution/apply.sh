#!/usr/bin/env bash
set -euo pipefail
context="${ASTRONA_KUBE_CONTEXT:-kind-astro-ats-084-lab-010-cap}"
if [[ "$(kubectl config current-context)" != "$context" ]]; then
  printf 'Refusing to operate on another Kubernetes context\n' >&2
  exit 1
fi
solution_directory="$(cd "$(dirname "$0")" && pwd)"
kubectl apply -f "$solution_directory/service-probe.yaml"
kubectl apply -f "$solution_directory/service-legacy.yaml"
legacy_ip="$(kubectl -n outpost-084-010-cap get pod legacy-backend -o jsonpath='{.status.podIP}')"
sed "s/<LEGACY_IP>/$legacy_ip/" "$solution_directory/endpointslice-legacy-manual.yaml" | kubectl apply -f -
kubectl apply -f "$solution_directory/service-probe-node.yaml"
# Wait until the EndpointSlice controller lists both probe pods as ready before the report reads the count.
for _ in $(seq 1 30); do
  ready_count="$(kubectl -n starfleet-084-010-cap get endpointslices -l kubernetes.io/service-name=probe -o jsonpath='{range .items[*].endpoints[?(@.conditions.ready==true)]}{.addresses[0]}{"\n"}{end}' | grep -c . || true)"
  [[ "$ready_count" == "2" ]] && break
  sleep 2
done
kubectl -n starfleet-084-010-cap create configmap service-report \
  --from-literal=probe-cluster-ip="$(kubectl -n starfleet-084-010-cap get service probe -o jsonpath='{.spec.clusterIP}')" \
  --from-literal=probe-endpoints="$ready_count"
