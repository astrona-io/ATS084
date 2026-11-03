#!/usr/bin/env bash
# Reference solution. Run only by `astrona test`.
set -euo pipefail
kubectl -n starfleet patch service probe --type json -p '[{"op":"replace","path":"/spec/selector","value":{"app":"probe"}},{"op":"replace","path":"/spec/ports","value":[{"name":"http","port":80,"targetPort":"http"}]}]'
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
    nodePort: 30082
YAML
for _ in $(seq 1 30); do kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe -o jsonpath='{.items[*].endpoints[*].addresses[0]}' | grep -q . && break; sleep 2; done
kubectl -n starfleet create configmap datapath-report \
  --from-literal=kube-proxy-pods="$(kubectl -n kube-system get pods -l k8s-app=kube-proxy --no-headers | wc -l | tr -d ' ')" \
  --from-literal=cilium-agents-ready="$(kubectl -n kube-system get daemonset cilium -o jsonpath='{.status.numberReady}')" \
  --from-literal=probe-cluster-ip="$(kubectl -n starfleet get service probe -o jsonpath='{.spec.clusterIP}')" \
  --from-literal=probe-endpoints="$(kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe -o jsonpath='{range .items[*].endpoints[?(@.conditions.ready==true)]}{.addresses[0]}{"\n"}{end}' | grep -c .)" \
  --dry-run=client -o yaml | kubectl apply -f -
