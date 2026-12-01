#!/usr/bin/env bash
# Creates the starting state: kube-proxy runs in iptables mode.
set -euo pipefail
context="${ASTRONA_KUBE_CONTEXT:-kind-astro-ats-084-lab-020-01-01}"
if [[ "$(kubectl config current-context)" != "$context" ]]; then
  printf 'Refusing to operate on another Kubernetes context\n' >&2
  exit 1
fi
lab_directory="$(cd "$(dirname "$0")/.." && pwd)"
kubectl wait --for=condition=Ready nodes --all --timeout=180s
kubectl -n kube-system rollout status daemonset/kube-proxy --timeout=180s
kubectl apply -f "$lab_directory/bootstrap/manifests/start.yaml"
kubectl -n starfleet-084-020-01-01 rollout status deployment/probe --timeout=180s
kubectl -n starfleet-084-020-01-01 wait --for=condition=Ready pod/shuttle --timeout=180s
