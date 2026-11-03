#!/usr/bin/env bash
# Reference solution. Run only by `astrona test`.
set -euo pipefail
kubectl apply -f - <<'YAML'
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: edge
  namespace: starfleet
spec:
  gatewayClassName: eg
  listeners:
  - name: http
    protocol: HTTP
    port: 80
    allowedRoutes:
      namespaces:
        from: Same
---
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: web
  namespace: starfleet
spec:
  parentRefs:
  - name: edge
  hostnames:
  - web.lab.test
  rules:
  - backendRefs:
    - name: web
      port: 9898
YAML
for _ in $(seq 1 30); do [ "$(kubectl -n starfleet get httproute web -o jsonpath='{.status.parents[0].conditions[?(@.type=="Accepted")].status}' 2>/dev/null)" = "True" ] && break; sleep 3; done
kubectl -n starfleet create configmap gateway-report \
  --from-literal=class-controller="$(kubectl get gatewayclass eg -o jsonpath='{.spec.controllerName}')" \
  --from-literal=route-accepted="$(kubectl -n starfleet get httproute web -o jsonpath='{.status.parents[0].conditions[?(@.type=="Accepted")].status}')" \
  --dry-run=client -o yaml | kubectl apply -f -
