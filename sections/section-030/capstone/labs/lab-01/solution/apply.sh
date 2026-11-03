#!/usr/bin/env bash
# Reference solution. Run only by `astrona test`.
set -euo pipefail
kubectl -n starfleet delete service probe-pods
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
kubectl -n outpost patch service probe-alias --type merge -p '{"spec":{"externalName":"probe.starfleet.svc.cluster.local"}}'
work="$(mktemp -d)"
kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' > "$work/Corefile"
awk '{print} $1=="ready" && !d {print "    rewrite name exact status.lab.test probe.starfleet.svc.cluster.local"; d=1}' "$work/Corefile" > "$work/Corefile.new"
kubectl -n kube-system create configmap coredns --from-file=Corefile="$work/Corefile.new" --dry-run=client -o yaml | kubectl apply -f -
kubectl -n starfleet apply -f - <<'YAML'
apiVersion: v1
kind: Pod
metadata:
  name: tuned
  namespace: starfleet
spec:
  dnsConfig:
    options:
    - name: ndots
      value: "1"
  containers:
  - name: client
    image: curlimages/curl:8.22.0
    command: ["sh", "-c", "while true; do sleep 30; done"]
YAML
kubectl -n starfleet wait --for=condition=Ready pod/tuned --timeout=120s
for _ in $(seq 1 30); do kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe-pods -o jsonpath='{.items[*].endpoints[*].addresses[0]}' | grep -q . && break; sleep 2; done
kubectl -n starfleet create configmap dns-report \
  --from-literal=cluster-domain="$(kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' | grep -E '^[[:space:]]*kubernetes ' | awk '{print $2; exit}')" \
  --from-literal=kube-dns-ip="$(kubectl -n kube-system get service kube-dns -o jsonpath='{.spec.clusterIP}')" \
  --from-literal=headless-addresses="$(kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe-pods -o jsonpath='{range .items[*].endpoints[?(@.conditions.ready==true)]}{.addresses[0]}{"\n"}{end}' | grep -c .)" \
  --dry-run=client -o yaml | kubectl apply -f -
