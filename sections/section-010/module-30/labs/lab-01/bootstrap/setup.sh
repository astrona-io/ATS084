#!/usr/bin/env bash
set -euo pipefail
context="${ASTRONA_KUBE_CONTEXT:-kind-astro-ats-084-lab-010-03-01}"
if [[ "$(kubectl config current-context)" != "$context" ]]; then
  printf 'Refusing to operate on another Kubernetes context\n' >&2
  exit 1
fi
lab_directory="$(cd "$(dirname "$0")/.." && pwd)"
kubectl wait --for=condition=Ready nodes --all --timeout=180s
kubectl apply -f "$lab_directory/bootstrap/manifests/start.yaml"
kubectl -n starfleet-084-010-03-01 rollout status deployment/probe --timeout=180s
kubectl -n starfleet-084-010-03-01 wait --for=condition=Ready pod/shuttle --timeout=180s
# Record the IPv4 cluster IP that probe got at the start, so the grader can
# tell that the Service was changed in place and not deleted and created again.
PROBE_START_IP=$(kubectl -n starfleet-084-010-03-01 get service probe -o jsonpath='{.spec.clusterIP}')
kubectl -n starfleet-084-010-03-01 create configmap probe-start --from-literal=cluster-ip="$PROBE_START_IP"
