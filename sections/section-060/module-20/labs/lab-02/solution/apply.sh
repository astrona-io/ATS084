#!/usr/bin/env bash
set -euo pipefail
context="${ASTRONA_KUBE_CONTEXT:-kind-astro-ats-084-lab-060-02-02}"
if [[ "$(kubectl config current-context)" != "$context" ]]; then
  printf 'Refusing to operate on another Kubernetes context\n' >&2
  exit 1
fi
solution_directory="$(cd "$(dirname "$0")" && pwd)"
kubectl apply -f "$solution_directory/gateway-edge.yaml"
kubectl apply -f "$solution_directory/referencegrant-allow-outpost.yaml"
kubectl apply -f "$solution_directory/httproute-catalog.yaml"
