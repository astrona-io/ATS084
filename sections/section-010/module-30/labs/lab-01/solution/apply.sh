#!/usr/bin/env bash
set -euo pipefail
context="${ASTRONA_KUBE_CONTEXT:-kind-astro-ats-084-lab-010-03-01}"
if [[ "$(kubectl config current-context)" != "$context" ]]; then
  printf 'Refusing to operate on another Kubernetes context\n' >&2
  exit 1
fi
solution_directory="$(cd "$(dirname "$0")" && pwd)"
kubectl apply -f "$solution_directory/service-probe.yaml"
kubectl apply -f "$solution_directory/service-probe-fixed.yaml"
kubectl apply -f "$solution_directory/servicecidr-starfleet-extra.yaml"
kubectl wait --for=condition=Ready servicecidr/starfleet-extra --timeout=60s
kubectl apply -f "$solution_directory/service-probe-extra.yaml"
