# Verify Services Without kube-proxy — Solution

You solve this lab with one Service and one ConfigMap, and you prove that Cilium, not kube-proxy, serves the node port. Keep `astrona submit --watch` running in a second terminal: it grades the lab again and again while you work and records nothing. Each check below turns green as you finish its task.

## Step 1: look at the starting state

List the DaemonSets in `kube-system` and the objects in the lab namespace:

```sh
kubectl -n kube-system get daemonset
kubectl -n starfleet-084-020-02-01 get deployment,service,pod
```

The DaemonSet list holds `cilium` and has no `kube-proxy`. Cilium is the network plugin, and with kube-proxy replacement turned on its agent also programs every Service into eBPF maps. eBPF is a Linux kernel feature that runs small, verified programs at hooks inside the kernel. Read the agent status line that says so:

```sh
kubectl -n kube-system exec daemonset/cilium -c cilium-agent -- cilium-dbg status | grep KubeProxyReplacement
```

The line starts with `KubeProxyReplacement:` and its first word is the status.

## Step 2: create the NodePort Service (check `probe-node`)

A NodePort Service opens one port on every node and sends the connections to the selected pods. Here the Cilium agent, not kube-proxy, attaches the programs that accept the node port. Save this as `service-probe-node.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe-node
  namespace: starfleet-084-020-02-01
spec:
  type: NodePort
  selector:
    app: probe
  ports:
  - port: 9898
    targetPort: 9898
    nodePort: 30081
```

Apply it:

```sh
kubectl apply -f service-probe-node.yaml
```

## Step 3: test the node port on each node (check `node-port-served`)

Read the InternalIP address of both nodes, then send a request from `shuttle` to each address on port 30081. Replace `<CONTROL_PLANE_IP>` and `<WORKER_IP>` with the addresses:

```sh
kubectl get nodes -o wide
kubectl -n starfleet-084-020-02-01 exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://<CONTROL_PLANE_IP>:30081/healthz
kubectl -n starfleet-084-020-02-01 exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://<WORKER_IP>:30081/healthz
```

Both commands must print `200`. The `probe` pods run on the worker only, so the request to the control-plane address proves that the node port is open on every node. Now ask the agent for its Service table and find the node port frontends:

```sh
kubectl -n kube-system exec daemonset/cilium -c cilium-agent -- cilium-dbg service list | grep 30081
```

Each line is a frontend, an address and port that Cilium accepts, with the type `NodePort`. The backends listed under the frontend are the addresses of the `probe` pods on port 9898.

## Step 4: write the report (check `datapath-report`)

Read the three values into shell variables. The first count is `0` on this cluster, because it has no kube-proxy pods:

```sh
KUBE_PROXY_PODS="$(kubectl -n kube-system get pods -l k8s-app=kube-proxy --no-headers 2>/dev/null | wc -l | tr -d ' ')"
CILIUM_AGENTS_READY="$(kubectl -n kube-system get daemonset cilium -o jsonpath='{.status.numberReady}')"
KUBE_PROXY_REPLACEMENT="$(kubectl -n kube-system exec daemonset/cilium -c cilium-agent -- cilium-dbg status | awk '/^KubeProxyReplacement:/ {print $2}')"
echo "$KUBE_PROXY_PODS $CILIUM_AGENTS_READY $KUBE_PROXY_REPLACEMENT"
```

Then create the ConfigMap from the variables:

```sh
kubectl -n starfleet-084-020-02-01 create configmap datapath-report \
  --from-literal=kube-proxy-pods="$KUBE_PROXY_PODS" \
  --from-literal=cilium-agents-ready="$CILIUM_AGENTS_READY" \
  --from-literal=kube-proxy-replacement="$KUBE_PROXY_REPLACEMENT"
```

Check the result with `kubectl -n starfleet-084-020-02-01 get configmap datapath-report -o yaml`.

## Step 5: submit

When `astrona submit --watch` shows every check passing, stop it and run `astrona submit`. This grades the lab for real, ends the attempt and removes the lab.

## Common pitfalls

> [!WARNING]
> Do not install kube-proxy to "fix" a Service. With kube-proxy replacement on, two components would handle the same packets, and the checks fail when a kube-proxy pod or DaemonSet exists.
>
> Write the values that the cluster reports, not values you expect. The grader reads the same commands live and compares them as text, so `True` is not the same as `true`.
>
> Test the node port with the InternalIP address of each node, not with the cluster IP. A request to the cluster IP does not use the node port at all.
