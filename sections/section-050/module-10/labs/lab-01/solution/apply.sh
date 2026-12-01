#!/usr/bin/env bash
set -euo pipefail
context="${ASTRONA_KUBE_CONTEXT:-kind-astro-ats-084-lab-050-01-01}"
if [[ "$(kubectl config current-context)" != "$context" ]]; then
  printf 'Refusing to operate on another Kubernetes context\n' >&2
  exit 1
fi
solution_directory="$(cd "$(dirname "$0")" && pwd)"
kubectl apply -f "$solution_directory/deployment-web.yaml"
kubectl apply -f "$solution_directory/service-web-peers.yaml"
kubectl -n starfleet-084-050-01-01 rollout status deployment/web --timeout=180s
