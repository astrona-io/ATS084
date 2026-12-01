#!/usr/bin/env bash
# Creates the starting state. UNTESTED: static checks only.
set -euo pipefail
if [[ "$(kubectl config current-context)" != "kind-astro-ats-084-playground-020-02" ]]; then
  printf 'Refusing to operate on another Kubernetes context\n' >&2
  exit 1
fi
bootstrap_directory="$(cd "$(dirname "$0")" && pwd)"
kubectl wait --for=condition=Ready nodes --all --timeout=180s
chart_path="$(mktemp)"
trap 'rm -f "$chart_path"' EXIT
curl --fail --silent --show-error --location --max-time 120 https://helm.cilium.io/cilium-1.20.5.tgz -o "$chart_path"
python3 - "$chart_path" <<'CHECKSUM'
import hashlib, sys
assert hashlib.sha256(open(sys.argv[1], 'rb').read()).hexdigest() == '0c7592eb75179ecf46dd3ec22145916f0164c4401214ea15afb5b230b1d11a21', 'Chart checksum differs'
CHECKSUM
helm upgrade --install cilium "$chart_path" --namespace kube-system --values "$bootstrap_directory/values.yaml" --set k8sServiceHost="astro-ats-084-playground-020-02-control-plane" --set k8sServicePort=6443 --wait --timeout 300s
kubectl -n kube-system rollout status daemonset/cilium --timeout=300s
kubectl wait --for=condition=Ready nodes --all --timeout=180s
kubectl apply -f "$bootstrap_directory/manifests/start.yaml"
kubectl -n starfleet rollout status deployment/probe --timeout=180s
kubectl -n starfleet wait --for=condition=Ready pod/shuttle --timeout=120s
kubectl -n outpost wait --for=condition=Ready pod/drifter --timeout=120s
