#!/usr/bin/env bash
# Reference solution: the same commands as solution.md, with bounded waits.
set -euo pipefail
context="${ASTRONA_KUBE_CONTEXT:-kind-astro-ats-084-lab-040-02-01}"
if [[ "$(kubectl config current-context)" != "$context" ]]; then
  printf 'Refusing to operate on another Kubernetes context\n' >&2
  exit 1
fi
namespace=starfleet-084-040-02-01
probe_pod=$(kubectl -n "$namespace" get pod -l app=probe -o jsonpath='{.items[0].metadata.name}')

# Ephemeral container next to the probe container.
kubectl -n "$namespace" debug "$probe_pod" --image=busybox:1.36.1 --target=probe -c inspector -- sleep 3600
for attempt in $(seq 1 30); do
  started=$(kubectl -n "$namespace" get pod "$probe_pod" -o jsonpath='{.status.ephemeralContainerStatuses[?(@.name=="inspector")].state.running.startedAt}')
  [[ -n "$started" ]] && break
  sleep 3
done
[[ -n "$started" ]] || { echo 'The inspector container did not start' >&2; exit 1; }
pod_ip=$(kubectl -n "$namespace" exec "$probe_pod" -c inspector -- hostname -i | tr -d '[:space:]')
kubectl -n "$namespace" exec "$probe_pod" -c inspector -- netstat -tln
node_name=$(kubectl -n "$namespace" get pod "$probe_pod" -o jsonpath='{.spec.nodeName}')

# Node debug pod: read the kube-proxy rule for the cluster IP of the Service.
kubectl -n "$namespace" debug "node/$node_name" --image=busybox:1.36.1 --profile=sysadmin -- sleep 600
debugger=""
for attempt in $(seq 1 30); do
  debugger=$(kubectl -n "$namespace" get pods -o name | grep node-debugger || true)
  [[ -n "$debugger" ]] && break
  sleep 2
done
[[ -n "$debugger" ]] || { echo 'The node debug pod was not created' >&2; exit 1; }
kubectl -n "$namespace" wait --for=condition=Ready "$debugger" --timeout=120s
cluster_ip=$(kubectl -n "$namespace" get service probe -o jsonpath='{.spec.clusterIP}')
service_chain=$(kubectl -n "$namespace" exec "$debugger" -- chroot /host iptables-save -t nat | grep -e "-A KUBE-SERVICES -d $cluster_ip/32" | grep -o 'KUBE-SVC-[A-Z0-9]*' | head -n 1)
kubectl -n "$namespace" delete "$debugger" --wait=false

kubectl -n "$namespace" create configmap evidence \
  --from-literal=pod-name="$probe_pod" \
  --from-literal=pod-ip="$pod_ip" \
  --from-literal=node-name="$node_name" \
  --from-literal=listening-port=9898 \
  --from-literal=service-chain="$service_chain"
