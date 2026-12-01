#!/usr/bin/env bash
set -euo pipefail
context="${ASTRONA_KUBE_CONTEXT:-kind-astro-ats-084-lab-060-01-01}"
if [[ "$(kubectl config current-context)" != "$context" ]]; then
  printf 'Refusing to operate on another Kubernetes context\n' >&2
  exit 1
fi
bootstrap_directory="$(cd "$(dirname "$0")" && pwd)"
kubectl wait --for=condition=Ready nodes --all --timeout=180s
bash "$bootstrap_directory/install-gateway.sh"
kubectl apply -f "$bootstrap_directory/manifests/start.yaml"
kubectl -n starfleet-084-060-01-01 rollout status deployment/web --timeout=180s
kubectl -n starfleet-084-060-01-01 wait --for=condition=Ready pod/shuttle --timeout=120s
