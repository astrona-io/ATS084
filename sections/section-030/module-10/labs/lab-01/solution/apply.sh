#!/usr/bin/env bash
# Reference solution. Run only by `astrona test`.
set -euo pipefail
kubectl -n starfleet apply -f - <<'YAML'
apiVersion: v1
kind: Service
metadata:
  name: probe-pods
  namespace: starfleet
spec:
  clusterIP: None
  selector:
    app: probe
  ports:
  - port: 9898
    targetPort: 9898
YAML
kubectl -n outpost apply -f - <<'YAML'
apiVersion: v1
kind: Service
metadata:
  name: probe-alias
  namespace: outpost
spec:
  type: ExternalName
  externalName: probe.starfleet.svc.cluster.local
YAML
kubectl -n starfleet create configmap dns-report \
  --from-literal=cluster-domain="$(kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' | grep -E '^[[:space:]]*kubernetes ' | awk '{print $2; exit}')" \
  --from-literal=first-search="$(kubectl -n starfleet exec shuttle -- cat /etc/resolv.conf | awk '/^search/{print $2; exit}')" \
  --from-literal=kube-dns-ip="$(kubectl -n kube-system get service kube-dns -o jsonpath='{.spec.clusterIP}')" \
  --dry-run=client -o yaml | kubectl apply -f -
