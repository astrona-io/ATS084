#!/usr/bin/env bash
set -euo pipefail
context="${ASTRONA_KUBE_CONTEXT:-kind-astro-ats-084-lab-030-cap}"
if [[ "$(kubectl config current-context)" != "$context" ]]; then
  printf 'Refusing to operate on another Kubernetes context\n' >&2
  exit 1
fi
solution_directory="$(cd "$(dirname "$0")" && pwd)"
work_directory="$(mktemp -d)"
trap 'rm -rf "$work_directory"' EXIT
# A Service cannot change its cluster IP, so recreate probe-pods as headless.
kubectl -n starfleet-084-030-cap delete service probe-pods
kubectl apply -f "$solution_directory/service-probe-pods.yaml"
kubectl apply -f "$solution_directory/service-probe-alias.yaml"
# The same edit that solution.md makes with kubectl edit: add one rewrite line
# after the ready line of the root server block and keep everything else.
kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' > "$work_directory/Corefile"
awk -v additions="$solution_directory/corefile-rewrite.txt" '
  { print }
  $1 == "ready" && !added { while ((getline line < additions) > 0) print line; added = 1 }
' "$work_directory/Corefile" > "$work_directory/Corefile.new"
kubectl -n kube-system create configmap coredns --from-file=Corefile="$work_directory/Corefile.new" --dry-run=client -o yaml | kubectl apply -f -
KUBE_DNS_IP=$(kubectl -n kube-system get service kube-dns -o jsonpath='{.spec.clusterIP}')
sed "s/<KUBE_DNS_IP>/$KUBE_DNS_IP/" "$solution_directory/pod-tuned.yaml" | kubectl apply -f -
kubectl -n starfleet-084-030-cap wait --for=condition=Ready pod/tuned --timeout=180s
for _ in $(seq 1 30); do
  READY_COUNT=$(kubectl -n starfleet-084-030-cap get endpointslices -l kubernetes.io/service-name=probe-pods -o jsonpath='{range .items[*].endpoints[?(@.conditions.ready==true)]}{.addresses[0]}{"\n"}{end}' | grep -c . || true)
  [ "$READY_COUNT" -ge 2 ] && break
  sleep 2
done
CLUSTER_DOMAIN=$(kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' | awk '$1 == "kubernetes" {print $2; exit}')
kubectl -n starfleet-084-030-cap create configmap dns-report \
  --from-literal=cluster-domain="$CLUSTER_DOMAIN" \
  --from-literal=kube-dns-ip="$KUBE_DNS_IP" \
  --from-literal=headless-addresses="$READY_COUNT"
