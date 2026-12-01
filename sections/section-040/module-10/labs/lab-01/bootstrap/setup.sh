#!/usr/bin/env bash
set -euo pipefail
context="${ASTRONA_KUBE_CONTEXT:-kind-astro-ats-084-lab-040-01-01}"
if [[ "$(kubectl config current-context)" != "$context" ]]; then
  printf 'Refusing to operate on another Kubernetes context\n' >&2
  exit 1
fi
lab_directory="$(cd "$(dirname "$0")/.." && pwd)"
kubectl wait --for=condition=Ready nodes --all --timeout=180s
kubectl apply -f "$lab_directory/bootstrap/manifests/start.yaml"
kubectl -n starfleet-084-040-01-01 rollout status deployment/orders --timeout=180s
kubectl -n starfleet-084-040-01-01 rollout status deployment/billing --timeout=180s
# The catalog readiness probe is broken on purpose, so its pod runs but never becomes ready.
kubectl -n starfleet-084-040-01-01 wait --for=jsonpath='{.status.phase}'=Running pod -l app=catalog --timeout=180s
kubectl -n starfleet-084-040-01-01 wait --for=condition=Ready pod/shuttle --timeout=180s
kubectl -n outpost-084-040-01-01 wait --for=condition=Ready pod/drifter --timeout=180s
