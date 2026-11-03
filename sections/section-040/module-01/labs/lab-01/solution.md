---
draft: true
exam_objectives:
- Troubleshooting Service Network Traffic
---
# Find And Fix Three Service Faults: Solution

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-040-01-01)"
```

## Step 1: Read the evidence for each Service

```sh
for s in orders billing catalog; do
  echo "--- $s"
  kubectl -n starfleet get service $s -o jsonpath='{.spec.selector} {.spec.ports[0].targetPort}{"\n"}'
  kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=$s
done
kubectl -n starfleet get pods --show-labels
kubectl -n starfleet describe pod -l app=catalog | grep -i -A3 readiness
```

The Service `orders` has no endpoints, and its selector is `app=order` while the Pods have `app=orders`. The Service `billing` has endpoints, so its target port is the suspect. The Service `catalog` has a selector that matches but its Pod is not ready, because the readiness probe checks a path that does not exist.

## Step 2: Repair the three faults

```sh
kubectl -n starfleet patch service orders --type merge -p '{"spec":{"selector":{"app":"orders"}}}'
kubectl -n starfleet patch service billing --type json -p '[{"op":"replace","path":"/spec/ports/0/targetPort","value":9898}]'
kubectl -n starfleet patch deployment catalog --type json -p '[{"op":"replace","path":"/spec/template/spec/containers/0/readinessProbe/httpGet/path","value":"/readyz"}]'
kubectl -n starfleet rollout status deployment/catalog --timeout=180s
```

## Step 3: Test and write the report

```sh
for s in orders billing catalog; do
  kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w "$s %{http_code}\n" http://$s.starfleet:9898/healthz
done
kubectl -n starfleet create configmap fault-report \
  --from-literal=orders-cause=selector \
  --from-literal=billing-cause=target-port \
  --from-literal=catalog-cause=readiness
```

## Common pitfalls

> [!WARNING]
> The report names the original cause, not the repair you applied. A Service whose Pod is not ready is a readiness fault even though the Service object is correct.

Submit with `astrona submit -c sections/section-040/module-01/labs/lab-01`. When you finish, remove the environment with `astrona destroy ats-084-lab-040-01-01`.
