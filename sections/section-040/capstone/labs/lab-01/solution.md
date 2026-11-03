---
draft: true
exam_objectives:
- Troubleshooting Service Network Traffic
---
# Service Troubleshooting Capstone: Solution

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-040-cap)"
```

## Step 1: Read the evidence

```sh
for s in shipping inventory returns; do
  echo "--- $s"
  kubectl -n starfleet get service $s -o yaml | grep -E 'targetPort|protocol|app:'
  kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=$s
done
kubectl -n starfleet get pods
kubectl -n starfleet get pods -l app=shipping -o jsonpath='{.items[0].spec.containers[0].ports}'
```

The Service `shipping` has no usable endpoint because its named target port `web` does not exist in the Pods, which name the port `http`. The Service `inventory` has a Pod that is not ready. The Service `returns` has a ready endpoint, so its UDP protocol is the suspect.

## Step 2: Repair the faults

```sh
kubectl -n starfleet patch service shipping --type json -p '[{"op":"replace","path":"/spec/ports/0/targetPort","value":"http"}]'
kubectl -n starfleet patch deployment inventory --type json -p '[{"op":"replace","path":"/spec/template/spec/containers/0/readinessProbe/httpGet/path","value":"/readyz"}]'
kubectl -n starfleet patch service returns --type json -p '[{"op":"replace","path":"/spec/ports/0/protocol","value":"TCP"}]'
kubectl -n starfleet rollout status deployment/inventory --timeout=180s
```

## Step 3: Test and write the report

```sh
for s in shipping inventory returns; do
  kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w "$s %{http_code}\n" http://$s.starfleet:9898/healthz
done
kubectl -n starfleet create configmap fault-report \
  --from-literal=shipping-cause=target-port \
  --from-literal=inventory-cause=readiness \
  --from-literal=returns-cause=protocol
```

## Common pitfalls

> [!WARNING]
> Name the original cause in the report. Read the slice before the repair, because after the repair the evidence is gone.

Submit with `astrona submit -c sections/section-040/capstone/labs/lab-01`. When you finish, remove the environment with `astrona destroy ats-084-lab-040-cap`.
