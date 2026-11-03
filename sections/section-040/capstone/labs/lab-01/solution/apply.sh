#!/usr/bin/env bash
# Reference solution. Run only by `astrona test`.
set -euo pipefail
kubectl -n starfleet patch service shipping --type json -p '[{"op":"replace","path":"/spec/ports/0/targetPort","value":"http"}]'
kubectl -n starfleet patch deployment inventory --type json -p '[{"op":"replace","path":"/spec/template/spec/containers/0/readinessProbe/httpGet/path","value":"/readyz"}]'
kubectl -n starfleet patch service returns --type json -p '[{"op":"replace","path":"/spec/ports/0/protocol","value":"TCP"}]'
kubectl -n starfleet rollout status deployment/inventory --timeout=180s
kubectl -n starfleet create configmap fault-report \
  --from-literal=shipping-cause=target-port \
  --from-literal=inventory-cause=readiness \
  --from-literal=returns-cause=protocol \
  --dry-run=client -o yaml | kubectl apply -f -
