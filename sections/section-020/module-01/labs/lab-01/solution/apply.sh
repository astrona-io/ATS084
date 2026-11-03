#!/usr/bin/env bash
# Reference solution. Run only by `astrona test`.
set -euo pipefail
MODE=$(kubectl -n kube-system get configmap kube-proxy -o jsonpath='{.data.config\.conf}' | grep -E '^mode:' | awk '{print $2}' | tr -d '"')
kubectl -n starfleet create configmap proxy-report \
  --from-literal=proxy-mode="$MODE" \
  --from-literal=proxy-pods-ready="$(kubectl -n kube-system get daemonset kube-proxy -o jsonpath='{.status.numberReady}')" \
  --from-literal=probe-cluster-ip="$(kubectl -n starfleet get service probe -o jsonpath='{.spec.clusterIP}')" \
  --from-literal=probe-endpoints="$(kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe -o jsonpath='{range .items[*].endpoints[?(@.conditions.ready==true)]}{.addresses[0]}{"\n"}{end}' | grep -c .)" \
  --dry-run=client -o yaml | kubectl apply -f -
