#!/usr/bin/env bash
# Reference solution. Run only by `astrona test`.
set -euo pipefail
kubectl -n starfleet patch service orders --type merge -p '{"spec":{"selector":{"app":"orders"}}}'
kubectl -n starfleet patch service billing --type json -p '[{"op":"replace","path":"/spec/ports/0/targetPort","value":9898}]'
kubectl -n starfleet patch deployment catalog --type json -p '[{"op":"replace","path":"/spec/template/spec/containers/0/readinessProbe/httpGet/path","value":"/readyz"}]'
kubectl -n starfleet rollout status deployment/catalog --timeout=180s
kubectl -n starfleet create configmap fault-report \
  --from-literal=orders-cause=selector \
  --from-literal=billing-cause=target-port \
  --from-literal=catalog-cause=readiness \
  --dry-run=client -o yaml | kubectl apply -f -
