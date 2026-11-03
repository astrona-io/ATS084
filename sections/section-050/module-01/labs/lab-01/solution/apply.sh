#!/usr/bin/env bash
# Reference solution. Run only by `astrona test`.
set -euo pipefail
kubectl -n starfleet patch deployment web -p '{"spec":{"template":{"spec":{"containers":[{"name":"web","startupProbe":{"httpGet":{"path":"/healthz","port":9898},"periodSeconds":2,"failureThreshold":30},"livenessProbe":{"httpGet":{"path":"/healthz","port":9898},"initialDelaySeconds":10,"periodSeconds":10},"readinessProbe":{"httpGet":{"path":"/readyz","port":9898},"periodSeconds":5,"failureThreshold":2}}]}}}}'
kubectl -n starfleet rollout status deployment/web --timeout=180s
kubectl -n starfleet create configmap probe-report \
  --from-literal=ready-endpoints="$(kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=web -o jsonpath='{range .items[*].endpoints[?(@.conditions.ready==true)]}{.addresses[0]}{"\n"}{end}' | grep -c .)" \
  --from-literal=readiness-path="$(kubectl -n starfleet get deployment web -o jsonpath='{.spec.template.spec.containers[0].readinessProbe.httpGet.path}')" \
  --dry-run=client -o yaml | kubectl apply -f -
