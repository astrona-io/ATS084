#!/usr/bin/env bash
set -euo pipefail
context="${ASTRONA_KUBE_CONTEXT:-kind-astro-ats-084-lab-010-02-02}"
if [[ "$(kubectl config current-context)" != "$context" ]]; then
  printf 'Refusing to operate on another Kubernetes context\n' >&2
  exit 1
fi
lab_directory="$(cd "$(dirname "$0")/.." && pwd)"
kubectl wait --for=condition=Ready nodes --all --timeout=180s
# Give each node a zone before any pod starts, so every endpoint gets its zone.
kubectl label node -l node-role.kubernetes.io/control-plane topology.kubernetes.io/zone=zone-a --overwrite
kubectl label node -l '!node-role.kubernetes.io/control-plane' topology.kubernetes.io/zone=zone-b --overwrite
kubectl apply -f "$lab_directory/bootstrap/manifests/start.yaml"
kubectl -n starfleet-084-010-02-02 rollout status deployment/probe --timeout=180s
kubectl -n starfleet-084-010-02-02 wait --for=condition=Ready pod/shuttle --timeout=180s
