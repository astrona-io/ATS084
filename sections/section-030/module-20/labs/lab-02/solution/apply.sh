#!/usr/bin/env bash
set -euo pipefail
context="${ASTRONA_KUBE_CONTEXT:-kind-astro-ats-084-lab-030-02-02}"
if [[ "$(kubectl config current-context)" != "$context" ]]; then
  printf 'Refusing to operate on another Kubernetes context\n' >&2
  exit 1
fi
solution_directory="$(cd "$(dirname "$0")" && pwd)"
KUBE_DNS_IP=$(kubectl -n kube-system get service kube-dns -o jsonpath='{.spec.clusterIP}')
sed "s/<KUBE_DNS_IP>/$KUBE_DNS_IP/" "$solution_directory/pod-tuned.yaml" | kubectl apply -f -
kubectl apply -f "$solution_directory/pod-scout.yaml"
kubectl -n starfleet-084-030-02-02 wait --for=condition=Ready pod/tuned pod/scout --timeout=180s
