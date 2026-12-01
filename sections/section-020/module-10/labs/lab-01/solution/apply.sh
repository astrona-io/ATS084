#!/usr/bin/env bash
# Reference solution. Run only by `astrona test`.
set -euo pipefail
context="${ASTRONA_KUBE_CONTEXT:-kind-astro-ats-084-lab-020-01-01}"
if [[ "$(kubectl config current-context)" != "$context" ]]; then
  printf 'Refusing to operate on another Kubernetes context\n' >&2
  exit 1
fi
solution_directory="$(cd "$(dirname "$0")" && pwd)"
# The same edit as `kubectl edit`: set the mode line of config.conf to nftables.
kubectl -n kube-system get configmap kube-proxy -o yaml \
  | sed -E 's/^([[:space:]]+)mode: .*$/\1mode: nftables/' \
  | kubectl replace -f -
kubectl -n kube-system rollout restart daemonset/kube-proxy
kubectl -n kube-system rollout status daemonset/kube-proxy --timeout=180s
kubectl apply -f "$solution_directory/service-probe-node.yaml"
