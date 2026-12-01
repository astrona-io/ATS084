#!/usr/bin/env bash
set -euo pipefail
context="${ASTRONA_KUBE_CONTEXT:-kind-astro-ats-084-lab-040-01-02}"
if [[ "$(kubectl config current-context)" != "$context" ]]; then
  printf 'Refusing to operate on another Kubernetes context\n' >&2
  exit 1
fi
lab_directory="$(cd "$(dirname "$0")/.." && pwd)"
kubectl wait --for=condition=Ready nodes --all --timeout=180s
kubectl apply -f "$lab_directory/bootstrap/manifests/start.yaml"
kubectl -n starfleet-084-040-01-02 rollout status deployment/returns --timeout=180s
kubectl -n starfleet-084-040-01-02 wait --for=jsonpath='{.status.phase}'=Running pod -l app=inventory --timeout=180s
kubectl -n starfleet-084-040-01-02 wait --for=condition=Ready pod/shuttle --timeout=180s
kubectl -n outpost-084-040-01-02 wait --for=condition=Ready pod/drifter --timeout=180s
