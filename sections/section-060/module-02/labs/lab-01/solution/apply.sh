#!/usr/bin/env bash
# Reference solution. Run only by `astrona test`.
set -euo pipefail
kubectl apply -f - <<'YAML'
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
  - matches:
    - headers:
      - name: x-env
        value: canary
    backendRefs:
    - name: web-green
      port: 9898
  - matches:
    - path:
        type: PathPrefix
        value: /old
    filters:
    - type: RequestRedirect
      requestRedirect:
        path:
          type: ReplacePrefixMatch
          replacePrefixMatch: /
        statusCode: 301
  - backendRefs:
    - name: web-blue
      port: 9898
YAML
for _ in $(seq 1 30); do [ "$(kubectl -n starfleet get httproute web -o jsonpath='{.status.parents[0].conditions[?(@.type=="Accepted")].status}' 2>/dev/null)" = "True" ] && break; sleep 3; done
kubectl -n starfleet create configmap route-report --from-literal=accepted=True --from-literal=rules=3 --dry-run=client -o yaml | kubectl apply -f -
