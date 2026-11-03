#!/usr/bin/env bash
# Creates the starting state. UNTESTED: static checks only.
set -euo pipefail
if [[ "$(kubectl config current-context)" != "kind-astro-ats-084-lab-040-cap" ]]; then
  printf 'Refusing to operate on another Kubernetes context\n' >&2
  exit 1
fi
bootstrap_directory="$(cd "$(dirname "$0")" && pwd)"
kubectl wait --for=condition=Ready nodes --all --timeout=180s
kubectl apply -f "$bootstrap_directory/manifests/start.yaml"
kubectl -n starfleet rollout status deployment/shipping --timeout=180s
kubectl -n starfleet rollout status deployment/returns --timeout=180s
kubectl -n starfleet wait --for=jsonpath='{.status.phase}'=Running pod -l app=inventory --timeout=180s
kubectl -n starfleet wait --for=condition=Ready pod/shuttle --timeout=120s
kubectl -n outpost wait --for=condition=Ready pod/drifter --timeout=120s
