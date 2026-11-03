#!/usr/bin/env bash
# Reference solution. Run only by `astrona test`.
set -euo pipefail
POD=$(kubectl -n starfleet get pod -l app=probe -o jsonpath='{.items[0].metadata.name}')
kubectl debug -n starfleet "$POD" --image=busybox:1.36.1 --target=probe -c inspector -- sleep 3600
kubectl -n starfleet wait --for=jsonpath='{.status.ephemeralContainerStatuses[0].state.running}' "pod/$POD" --timeout=90s
kubectl -n starfleet exec "$POD" -c inspector -- netstat -tln
kubectl -n starfleet exec "$POD" -c inspector -- hostname -i
POD=$(kubectl -n starfleet get pod -l app=probe -o jsonpath='{.items[0].metadata.name}')
kubectl -n starfleet create configmap evidence \
  --from-literal=pod-name="$POD" \
  --from-literal=pod-ip="$(kubectl -n starfleet exec "$POD" -c inspector -- hostname -i | tr -d '[:space:]')" \
  --from-literal=node-name="$(kubectl -n starfleet get pod "$POD" -o jsonpath='{.spec.nodeName}')" \
  --from-literal=listening-port="$(kubectl -n starfleet get pod "$POD" -o jsonpath='{.spec.containers[0].ports[0].containerPort}')" \
  --dry-run=client -o yaml | kubectl apply -f -
