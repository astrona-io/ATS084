#!/usr/bin/env bash
# Creates the starting state of the playground.
set -euo pipefail
context="${ASTRONA_KUBE_CONTEXT:-kind-astro-ats-084-playground-010-02}"
if [[ "$(kubectl config current-context)" != "$context" ]]; then
  printf 'Refusing to operate on another Kubernetes context\n' >&2
  exit 1
fi
bootstrap_directory="$(cd "$(dirname "$0")" && pwd)"
kubectl wait --for=condition=Ready nodes --all --timeout=180s
# Give each node a zone before any pod starts, so every endpoint gets its zone.
kubectl label node -l node-role.kubernetes.io/control-plane topology.kubernetes.io/zone=zone-a --overwrite
kubectl label node -l '!node-role.kubernetes.io/control-plane' topology.kubernetes.io/zone=zone-b --overwrite
kubectl apply -f "$bootstrap_directory/manifests/start.yaml"
kubectl -n starfleet rollout status deployment/probe --timeout=180s
kubectl -n starfleet wait --for=condition=Ready pod/shuttle --timeout=120s
kubectl -n outpost wait --for=condition=Ready pod/drifter --timeout=120s
