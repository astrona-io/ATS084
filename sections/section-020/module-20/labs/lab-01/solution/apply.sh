#!/usr/bin/env bash
# Reference solution. Run only by `astrona test`.
set -euo pipefail
context="${ASTRONA_KUBE_CONTEXT:-kind-astro-ats-084-lab-020-02-01}"
if [[ "$(kubectl config current-context)" != "$context" ]]; then
  printf 'Refusing to operate on another Kubernetes context\n' >&2
  exit 1
fi
solution_directory="$(cd "$(dirname "$0")" && pwd)"
kubectl apply -f "$solution_directory/service-probe-node.yaml"
KUBE_PROXY_PODS="$(kubectl -n kube-system get pods -l k8s-app=kube-proxy --no-headers 2>/dev/null | wc -l | tr -d ' ')"
CILIUM_AGENTS_READY="$(kubectl -n kube-system get daemonset cilium -o jsonpath='{.status.numberReady}')"
KUBE_PROXY_REPLACEMENT="$(kubectl -n kube-system exec daemonset/cilium -c cilium-agent -- cilium-dbg status | awk '/^KubeProxyReplacement:/ {print $2}')"
kubectl -n starfleet-084-020-02-01 create configmap datapath-report \
  --from-literal=kube-proxy-pods="$KUBE_PROXY_PODS" \
  --from-literal=cilium-agents-ready="$CILIUM_AGENTS_READY" \
  --from-literal=kube-proxy-replacement="$KUBE_PROXY_REPLACEMENT" \
  --dry-run=client -o yaml | kubectl apply -f -
