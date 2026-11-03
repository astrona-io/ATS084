#!/usr/bin/env bash
# Reference solution. Run only by `astrona test`.
set -euo pipefail
kubectl -n starfleet patch service probe --type json -p '[{"op":"replace","path":"/spec/selector","value":{"app":"probe"}},{"op":"replace","path":"/spec/ports","value":[{"name":"http","port":80,"targetPort":"http"}]}]'
LEGACY_IP=$(kubectl -n outpost get pod legacy-backend -o jsonpath='{.status.podIP}')
kubectl -n starfleet apply -f - <<YAML
apiVersion: v1
kind: Service
metadata:
  name: legacy
  namespace: starfleet
spec:
  ports:
  - port: 9898
    targetPort: 9898
---
apiVersion: discovery.k8s.io/v1
kind: EndpointSlice
metadata:
  name: legacy-manual
  namespace: starfleet
  labels:
    kubernetes.io/service-name: legacy
addressType: IPv4
ports:
- port: 9898
endpoints:
- addresses:
  - $LEGACY_IP
YAML
kubectl -n starfleet apply -f - <<'YAML'
apiVersion: v1
kind: Service
metadata:
  name: probe-node
  namespace: starfleet
spec:
  type: NodePort
  externalTrafficPolicy: Local
  selector:
    app: probe
  ports:
  - port: 80
    targetPort: http
    nodePort: 30080
YAML
for _ in $(seq 1 30); do kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe -o jsonpath='{.items[*].endpoints[*].addresses[0]}' | grep -q . && break; sleep 2; done
kubectl -n starfleet create configmap service-report \
  --from-literal=probe-cluster-ip="$(kubectl -n starfleet get service probe -o jsonpath='{.spec.clusterIP}')" \
  --from-literal=probe-endpoints="$(kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe -o jsonpath='{range .items[*].endpoints[?(@.conditions.ready==true)]}{.addresses[0]}{"\n"}{end}' | grep -c .)" \
  --dry-run=client -o yaml | kubectl apply -f -
