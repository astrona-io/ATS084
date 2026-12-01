#!/usr/bin/env bash
# Reference solution. Run only by `astrona test`.
set -euo pipefail
work="$(mktemp -d)"
kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' > "$work/Corefile"
awk '{print} $1=="ready" && !d {print "    rewrite name exact status.lab.test probe.starfleet.svc.cluster.local"; d=1}' "$work/Corefile" > "$work/Corefile.new"
printf '\ncorp.test:53 {\n    errors\n    cache 30\n    forward . 192.0.2.53\n}\n' >> "$work/Corefile.new"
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
      value: "2"
  containers:
  - name: client
    image: curlimages/curl:8.22.0
    command: ["sh", "-c", "while true; do sleep 30; done"]
YAML
kubectl -n starfleet wait --for=condition=Ready pod/tuned --timeout=120s
