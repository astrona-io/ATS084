#!/usr/bin/env bash
# Reference solution: applies the same files as solution.md, in the same order.
set -euo pipefail
context="${ASTRONA_KUBE_CONTEXT:-kind-astro-ats-084-lab-040-01-02}"
if [[ "$(kubectl config current-context)" != "$context" ]]; then
  printf 'Refusing to operate on another Kubernetes context\n' >&2
  exit 1
fi
solution_directory="$(cd "$(dirname "$0")" && pwd)"
kubectl apply -f "$solution_directory/deployment-inventory.yaml"
kubectl -n starfleet-084-040-01-02 rollout status deployment/inventory --timeout=180s
kubectl apply -f "$solution_directory/service-returns.yaml"
kubectl apply -f "$solution_directory/configmap-fault-report.yaml"
