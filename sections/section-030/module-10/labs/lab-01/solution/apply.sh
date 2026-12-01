#!/usr/bin/env bash
set -euo pipefail
context="${ASTRONA_KUBE_CONTEXT:-kind-astro-ats-084-lab-030-01-01}"
if [[ "$(kubectl config current-context)" != "$context" ]]; then
  printf 'Refusing to operate on another Kubernetes context\n' >&2
  exit 1
fi
solution_directory="$(cd "$(dirname "$0")" && pwd)"
kubectl apply -f "$solution_directory/service-probe-pods.yaml"
kubectl -n starfleet-084-030-01-01 delete pod beacon --wait=true
kubectl apply -f "$solution_directory/pod-beacon.yaml"
kubectl -n starfleet-084-030-01-01 wait --for=condition=Ready pod/beacon --timeout=180s
kubectl apply -f "$solution_directory/service-probe-alias.yaml"
CLUSTER_DOMAIN=$(kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' | awk '$1 == "kubernetes" {print $2; exit}')
FIRST_SEARCH=$(kubectl -n starfleet-084-030-01-01 exec shuttle -- cat /etc/resolv.conf | awk '$1 == "search" {print $2; exit}')
KUBE_DNS_IP=$(kubectl -n kube-system get service kube-dns -o jsonpath='{.spec.clusterIP}')
kubectl -n starfleet-084-030-01-01 create configmap dns-report \
  --from-literal=cluster-domain="$CLUSTER_DOMAIN" \
  --from-literal=first-search="$FIRST_SEARCH" \
  --from-literal=kube-dns-ip="$KUBE_DNS_IP"
