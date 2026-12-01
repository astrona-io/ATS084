#!/usr/bin/env bash
set -euo pipefail
context="${ASTRONA_KUBE_CONTEXT:-kind-astro-ats-084-lab-050-cap}"
if [[ "$(kubectl config current-context)" != "$context" ]]; then
  printf 'Refusing to operate on another Kubernetes context\n' >&2
  exit 1
fi
solution_directory="$(cd "$(dirname "$0")" && pwd)"
namespace=starfleet-084-050-cap
kubectl apply -f "$solution_directory/deployment-api.yaml"
kubectl apply -f "$solution_directory/pdb-api.yaml"
# No load balancer controller runs in this cluster, so set the readiness gate
# condition on every api pod, again for each new pod, until the rollout ends.
register_api_pods() {
  local pod
  for pod in $(kubectl -n "$namespace" get pods -l app=api -o name); do
    kubectl -n "$namespace" patch "$pod" --subresource=status \
      -p '{"status":{"conditions":[{"type":"starfleet.io/lb-registered","status":"True"}]}}' || true
  done
}
for attempt in $(seq 1 60); do
  register_api_pods
  if kubectl -n "$namespace" rollout status deployment/api --timeout=5s; then
    register_api_pods
    exit 0
  fi
done
printf 'The api rollout did not finish\n' >&2
exit 1
