#!/usr/bin/env bash
# Reference solution. Run only by `astrona test`.
set -euo pipefail
kubectl -n starfleet apply -f - <<'YAML'
apiVersion: v1
kind: Service
metadata:
  name: probe-node
  namespace: starfleet
spec:
  type: NodePort
  selector:
    app: probe
  ports:
  - port: 9898
    targetPort: 9898
    nodePort: 30081
YAML
kubectl -n starfleet create configmap datapath-report \
  --from-literal=kube-proxy-pods="$(kubectl -n kube-system get pods -l k8s-app=kube-proxy --no-headers | wc -l | tr -d ' ')" \
  --from-literal=cilium-agents-ready="$(kubectl -n kube-system get daemonset cilium -o jsonpath='{.status.numberReady}')" \
  --from-literal=probe-cluster-ip="$(kubectl -n starfleet get service probe -o jsonpath='{.spec.clusterIP}')" \
  --dry-run=client -o yaml | kubectl apply -f -
