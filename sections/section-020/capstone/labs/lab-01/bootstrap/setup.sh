#!/usr/bin/env bash
# Creates the starting state: Cilium 1.21.0-pre.4 replaces kube-proxy and the Service probe is broken.
set -euo pipefail
context="${ASTRONA_KUBE_CONTEXT:-kind-astro-ats-084-lab-020-cap}"
if [[ "$(kubectl config current-context)" != "$context" ]]; then
  printf 'Refusing to operate on another Kubernetes context\n' >&2
  exit 1
fi
cluster="${ASTRONA_KIND_CLUSTER:-astro-ats-084-lab-020-cap}"
lab_directory="$(cd "$(dirname "$0")/.." && pwd)"
chart_path="$(mktemp)"
trap 'rm -f "$chart_path"' EXIT
curl --fail --silent --show-error --location --max-time 120 https://helm.cilium.io/cilium-1.21.0-pre.4.tgz -o "$chart_path"
python3 - "$chart_path" <<'CHECKSUM'
import hashlib, sys
assert hashlib.sha256(open(sys.argv[1], 'rb').read()).hexdigest() == 'c913f29730b65d916433a19eed24c557db2c6fa75d4039e03895f0aa09f51bb2', 'Chart checksum differs'
CHECKSUM
helm upgrade --install cilium "$chart_path" --namespace kube-system --values "$lab_directory/bootstrap/values.yaml" --set k8sServiceHost="$cluster-control-plane" --set k8sServicePort=6443 --wait --timeout 300s
kubectl -n kube-system rollout status daemonset/cilium --timeout=300s
kubectl -n kube-system rollout status deployment/hubble-relay --timeout=300s
kubectl -n kube-system rollout status deployment/hubble-ui --timeout=300s
kubectl wait --for=condition=Ready nodes --all --timeout=180s
kubectl apply -f "$lab_directory/bootstrap/manifests/start.yaml"
kubectl -n starfleet-084-020-cap rollout status deployment/probe --timeout=180s
kubectl -n starfleet-084-020-cap wait --for=condition=Ready pod/shuttle --timeout=180s
