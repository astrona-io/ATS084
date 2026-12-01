#!/usr/bin/env bash
set -euo pipefail
context="${ASTRONA_KUBE_CONTEXT:-kind-astro-ats-084-lab-040-01-01}"
if [[ "$(kubectl config current-context)" != "$context" ]]; then
  printf 'Refusing to operate on another Kubernetes context\n' >&2
  exit 1
fi
solution_directory="$(cd "$(dirname "$0")" && pwd)"
kubectl apply -f "$solution_directory/service-orders.yaml"
kubectl apply -f "$solution_directory/service-billing.yaml"
kubectl apply -f "$solution_directory/deployment-catalog.yaml"
kubectl -n starfleet-084-040-01-01 rollout status deployment/catalog --timeout=180s
kubectl apply -f "$solution_directory/configmap-fault-report.yaml"
