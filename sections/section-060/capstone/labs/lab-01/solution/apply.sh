#!/usr/bin/env bash
# Reference solution. Run only by `astrona test`.
set -euo pipefail
kubectl -n starfleet patch gateway edge --type=merge -p '{"spec":{"listeners":[{"name":"http","protocol":"HTTP","port":80,"allowedRoutes":{"namespaces":{"from":"All"}}}]}}'
kubectl apply -f - <<'YAML'
apiVersion: gateway.networking.k8s.io/v1beta1
kind: ReferenceGrant
metadata:
  name: allow-outpost
  namespace: starfleet
spec:
  from:
  - group: gateway.networking.k8s.io
    kind: HTTPRoute
    namespace: outpost
  to:
  - group: ""
    kind: Service
---
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: catalog
  namespace: outpost
spec:
  parentRefs:
  - name: edge
    namespace: starfleet
  hostnames:
  - catalog.lab.test
  rules:
  - matches:
    - path:
        type: PathPrefix
        value: /legacy
    filters:
    - type: RequestRedirect
      requestRedirect:
        path:
          type: ReplacePrefixMatch
          replacePrefixMatch: /
        statusCode: 301
  - backendRefs:
    - name: catalog-stable
      namespace: starfleet
      port: 9898
      weight: 90
    - name: catalog-canary
      namespace: starfleet
      port: 9898
      weight: 10
YAML
for _ in $(seq 1 30); do [ "$(kubectl -n outpost get httproute catalog -o jsonpath='{.status.parents[0].conditions[?(@.type=="ResolvedRefs")].status}' 2>/dev/null)" = "True" ] && break; sleep 3; done
kubectl -n starfleet create configmap gateway-report \
  --from-literal=route-accepted="$(kubectl -n outpost get httproute catalog -o jsonpath='{.status.parents[0].conditions[?(@.type=="Accepted")].status}')" \
  --from-literal=refs-resolved="$(kubectl -n outpost get httproute catalog -o jsonpath='{.status.parents[0].conditions[?(@.type=="ResolvedRefs")].status}')" \
  --dry-run=client -o yaml | kubectl apply -f -
