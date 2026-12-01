# Repair A Service And Expose It On A Cilium Cluster — Solution

You solve this lab with two Service files and one ConfigMap. Keep `astrona submit --watch` running in a second terminal: it grades the lab again and again while you work and records nothing. Each check below turns green as you finish its task.

## Step 1: look at the starting state

Read the Service `probe`, its EndpointSlices and the labels and ports of the pods:

```sh
kubectl -n starfleet-084-020-cap get service probe -o yaml
kubectl -n starfleet-084-020-cap get endpointslices -l kubernetes.io/service-name=probe
kubectl -n starfleet-084-020-cap get pods --show-labels
kubectl -n starfleet-084-020-cap get deployment probe -o jsonpath='{.spec.template.spec.containers[0].ports}{"\n"}'
```

The Service selects `app: probe-api`, but the pods carry `app: probe`, so the EndpointSlice lists no endpoints. The port list has port 80 and no `targetPort`, so the Service would send traffic to port 80 of the pods, where nothing listens. The pods name their port 9898 `http`.

## Step 2: repair the Service probe (check `probe-repaired`)

The selector decides which pods become endpoints, and `targetPort` decides which pod port receives the traffic. A named `targetPort` follows the port name of each pod, so it keeps working if the number changes. Save this as `service-probe.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe
  namespace: starfleet-084-020-cap
spec:
  selector:
    app: probe
  ports:
  - name: http
    port: 80
    targetPort: http
```

Apply it:

```sh
kubectl apply -f service-probe.yaml
```

Then check the result. The EndpointSlice now lists the two pod addresses, and the request must print `200`:

```sh
kubectl -n starfleet-084-020-cap get endpointslices -l kubernetes.io/service-name=probe
kubectl -n starfleet-084-020-cap exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe.starfleet-084-020-cap/healthz
```

## Step 3: create the NodePort Service (check `probe-node-local`)

`externalTrafficPolicy: Local` tells the component that serves Services to send outside traffic only to endpoints on the node that received it. The client address is then kept, and a node without a local endpoint does not forward the connection. On this cluster the Cilium agent applies the policy. Save this as `service-probe-node.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe-node
  namespace: starfleet-084-020-cap
spec:
  type: NodePort
  externalTrafficPolicy: Local
  selector:
    app: probe
  ports:
  - port: 80
    targetPort: http
    nodePort: 30082
```

Apply it:

```sh
kubectl apply -f service-probe-node.yaml
```

Then check the result. Both `probe` pods run on the worker, because the control-plane node of kind does not accept ordinary pods. Read the worker's InternalIP address, replace `<WORKER_IP>`, and send a request from `shuttle`. It must print `200`. Then find the node port frontends in the Service table of the Cilium agent:

```sh
kubectl get nodes -o wide
kubectl -n starfleet-084-020-cap exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://<WORKER_IP>:30082/healthz
kubectl -n kube-system exec daemonset/cilium -c cilium-agent -- cilium-dbg service list | grep 30082
```

## Step 4: record the datapath (check `report-datapath`)

Read the number of kube-proxy pods, which is `0` on this cluster, and the number of ready Cilium agents:

```sh
KUBE_PROXY_PODS="$(kubectl -n kube-system get pods -l k8s-app=kube-proxy --no-headers 2>/dev/null | wc -l | tr -d ' ')"
CILIUM_AGENTS_READY="$(kubectl -n kube-system get daemonset cilium -o jsonpath='{.status.numberReady}')"
echo "$KUBE_PROXY_PODS $CILIUM_AGENTS_READY"
```

## Step 5: record the probe values (check `report-probe`)

Read the cluster IP of `probe` and count its ready endpoint addresses. Do this after the repair, so the count is the final one:

```sh
PROBE_CLUSTER_IP="$(kubectl -n starfleet-084-020-cap get service probe -o jsonpath='{.spec.clusterIP}')"
READY_ENDPOINTS="$(kubectl -n starfleet-084-020-cap get endpointslices -l kubernetes.io/service-name=probe -o jsonpath='{range .items[*].endpoints[?(@.conditions.ready==true)]}{.addresses[0]}{"\n"}{end}' | grep -c .)"
echo "$PROBE_CLUSTER_IP $READY_ENDPOINTS"
```

Then create the ConfigMap with all four keys:

```sh
kubectl -n starfleet-084-020-cap create configmap datapath-report \
  --from-literal=kube-proxy-pods="$KUBE_PROXY_PODS" \
  --from-literal=cilium-agents-ready="$CILIUM_AGENTS_READY" \
  --from-literal=probe-cluster-ip="$PROBE_CLUSTER_IP" \
  --from-literal=probe-endpoints="$READY_ENDPOINTS"
```

The last echo printed `2` endpoints. If it printed `0`, repair the Service first, delete the ConfigMap and create it again.

## Step 6: submit

When `astrona submit --watch` shows every check passing, stop it and run `astrona submit`. This grades the lab for real, ends the attempt and removes the lab.

## Common pitfalls

> [!WARNING]
> A Service with a wrong selector has no endpoints, and no datapath can fix that. Read the EndpointSlice before you look at Cilium.
>
> Without `targetPort`, the Service sends traffic to its own `port` (80) on the pods, where podinfo does not listen.
>
> With `externalTrafficPolicy: Local`, test the node port on a node that runs a `probe` pod. A count of zero kube-proxy pods is the correct value on this cluster.
