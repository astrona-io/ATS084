---
draft: true
exam_objectives:
- Troubleshooting Service Network Traffic
---
# Collect Evidence With A Debug Container: Solution

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-040-02-01)"
```

## Step 1: Add the ephemeral container

```sh
POD=$(kubectl -n starfleet get pod -l app=probe -o jsonpath='{.items[0].metadata.name}')
kubectl debug -n starfleet "$POD" --image=busybox:1.36.1 --target=probe -c inspector -- sleep 3600
kubectl -n starfleet wait --for=jsonpath='{.status.ephemeralContainerStatuses[0].state.running}' "pod/$POD" --timeout=90s
```

The command starts the container in the running Pod. The wait ends when the container is running.

## Step 2: Read the evidence from inside the Pod

```sh
POD=$(kubectl -n starfleet get pod -l app=probe -o jsonpath='{.items[0].metadata.name}')
kubectl -n starfleet exec "$POD" -c inspector -- netstat -tln
kubectl -n starfleet exec "$POD" -c inspector -- hostname -i
```

The first command lists the listening sockets. Find the port of the application. The second prints the address of the Pod.

## Step 3: Save the evidence

```sh
POD=$(kubectl -n starfleet get pod -l app=probe -o jsonpath='{.items[0].metadata.name}')
kubectl -n starfleet create configmap evidence \
  --from-literal=pod-name="$POD" \
  --from-literal=pod-ip="$(kubectl -n starfleet exec "$POD" -c inspector -- hostname -i | tr -d '[:space:]')" \
  --from-literal=node-name="$(kubectl -n starfleet get pod "$POD" -o jsonpath='{.spec.nodeName}')" \
  --from-literal=listening-port="$(kubectl -n starfleet get pod "$POD" -o jsonpath='{.spec.containers[0].ports[0].containerPort}')"
```

## Common pitfalls

> [!WARNING]
> Do not delete the Pod after you add the container. The container lives only as long as the Pod, and a new Pod does not have it.

Submit with `astrona submit -c sections/section-040/module-20/labs/lab-01`. When you finish, remove the environment with `astrona destroy ats-084-lab-040-02-01`.
