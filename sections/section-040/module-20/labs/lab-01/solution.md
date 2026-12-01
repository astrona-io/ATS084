# Collect Evidence With A Debug Container — Solution

You solve this lab with two debug tools: an ephemeral container inside the `probe` pod and a debug pod on the node. Keep `astrona submit --watch` running in a second terminal: it grades the lab again and again while you work and records nothing. Each check below turns green as you finish its task.

## Step 1: look at the starting state

Find the `probe` pod, its node and the cluster IP of the Service:

```sh
kubectl -n starfleet-084-040-02-01 get pods -o wide
kubectl -n starfleet-084-040-02-01 get service probe
```

The task asks for the evidence from a separate debug container. Many production images have no shell or network tools, and a pod spec cannot gain a new regular container without a restart, so an ephemeral container is the tool that works on every pod.

## Step 2: add the inspector container (check `inspector-running`)

An ephemeral container is a temporary container that `kubectl debug` adds to a running pod through the `ephemeralcontainers` subresource. It shares the network namespace of the pod. The option `--target=probe` also makes it share the process namespace of the `probe` container, so it can see the application process.

```sh
POD=$(kubectl -n starfleet-084-040-02-01 get pod -l app=probe -o jsonpath='{.items[0].metadata.name}')
kubectl -n starfleet-084-040-02-01 debug "$POD" --image=busybox:1.36.1 --target=probe -c inspector -- sleep 3600
```

The command `sleep 3600` keeps the container running for an hour. Check that the kubelet started it:

```sh
kubectl -n starfleet-084-040-02-01 get pod "$POD" -o jsonpath='{.status.ephemeralContainerStatuses[0].state}{"\n"}'
```

The output shows a `running` state with a start time.

## Step 3: record the pod name, IP address and node (check `evidence-pod`)

Read the address from inside the pod. `hostname -i` prints the address that the pod's own `/etc/hosts` file gives its host name, which is the pod IP:

```sh
POD_IP=$(kubectl -n starfleet-084-040-02-01 exec "$POD" -c inspector -- hostname -i | tr -d '[:space:]')
NODE=$(kubectl -n starfleet-084-040-02-01 get pod "$POD" -o jsonpath='{.spec.nodeName}')
echo "$POD $POD_IP $NODE"
```

Compare `$POD_IP` with the `IP` column of `kubectl get pods -o wide`. They must be the same.

## Step 4: read the listening port (check `evidence-port`)

`netstat -tln` lists the TCP sockets in the listening state of the network namespace where it runs. In the inspector container, that is the namespace of the pod:

```sh
kubectl -n starfleet-084-040-02-01 exec "$POD" -c inspector -- netstat -tln
```

podinfo listens on port 9898. The local address column shows whether the socket accepts connections on every address of the pod or only on `127.0.0.1`.

## Step 5: find the kube-proxy chain of the Service (check `evidence-service-chain`)

kube-proxy writes the rules for each Service on every node. In iptables mode, the `nat` table has one rule in the chain `KUBE-SERVICES` for each cluster IP and port, and that rule jumps to a chain named `KUBE-SVC-<hash>`. You read the rules on the node with a node debug pod. The profile `sysadmin` makes the debug container privileged, which `chroot /host` needs:

```sh
kubectl -n starfleet-084-040-02-01 debug "node/$NODE" --image=busybox:1.36.1 --profile=sysadmin -- sleep 600
DEBUGGER=$(kubectl -n starfleet-084-040-02-01 get pods -o name | grep node-debugger)
kubectl -n starfleet-084-040-02-01 wait --for=condition=Ready "$DEBUGGER" --timeout=120s
CLUSTER_IP=$(kubectl -n starfleet-084-040-02-01 get service probe -o jsonpath='{.spec.clusterIP}')
kubectl -n starfleet-084-040-02-01 exec "$DEBUGGER" -- chroot /host iptables-save -t nat | grep -e "-A KUBE-SERVICES -d $CLUSTER_IP/32"
```

The line ends in `-j KUBE-SVC-` and a hash. Store the chain name and remove the debug pod, which has full access to the node:

```sh
CHAIN=$(kubectl -n starfleet-084-040-02-01 exec "$DEBUGGER" -- chroot /host iptables-save -t nat | grep -e "-A KUBE-SERVICES -d $CLUSTER_IP/32" | grep -o 'KUBE-SVC-[A-Z0-9]*' | head -n 1)
kubectl -n starfleet-084-040-02-01 delete "$DEBUGGER" --wait=false
```

## Step 6: create the evidence ConfigMap and test it

The values come from your cluster, so create the ConfigMap from the shell variables:

```sh
kubectl -n starfleet-084-040-02-01 create configmap evidence \
  --from-literal=pod-name="$POD" \
  --from-literal=pod-ip="$POD_IP" \
  --from-literal=node-name="$NODE" \
  --from-literal=listening-port=9898 \
  --from-literal=service-chain="$CHAIN"
kubectl -n starfleet-084-040-02-01 get configmap evidence -o yaml
```

Every key must have a value. An empty `service-chain` means the `grep` found no rule: check the cluster IP and run the search again.

## Step 7: submit

When `astrona submit --watch` shows every check passing, stop it and run `astrona submit`. This grades the lab for real, ends the attempt and removes the lab.

## Common pitfalls

> [!WARNING]
> Do not use `--copy-to`. A copy is a new pod with a new name and address, so its values do not match the `probe` pod.
>
> Do not leave out `--target=probe` or change the image. The grader requires `busybox:1.36.1` and the target container `probe`.
>
> Do not take the address from the Service. `pod-ip` is the pod IP, and `service-chain` is the `KUBE-SVC-…` chain name, not the cluster IP or a `KUBE-SEP-…` chain.
