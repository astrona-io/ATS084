# Map Named Ports And Pin A Client — Solution

You solve this lab with two Service files. Keep `astrona submit --watch` running in a second terminal: it grades the lab again and again while you work and records nothing. Each check below turns green as you finish its task.

## Step 1: look at the starting state

Read the ports of the Service, the ports that the EndpointSlice resolved, and the named ports of the containers:

```sh
kubectl -n starfleet-084-010-02-01 get service probe -o yaml
kubectl -n starfleet-084-010-02-01 get endpointslices -l kubernetes.io/service-name=probe -o yaml
kubectl -n starfleet-084-010-02-01 get deployment probe -o jsonpath='{.spec.template.spec.containers[0].ports}{"\n"}'
```

The Service port has no `targetPort`, so the API server set `targetPort: 80`, and the EndpointSlice lists port 80. The containers listen on 9898 (`http`) and 9797 (`metrics`). The Service has endpoints, but every connection goes to a port where nothing listens.

## Step 2: map both ports and pin the client (checks `http-port`, `metrics-port` and `client-affinity`)

All three tasks change the Service `probe`, so one file covers them. A Service with more than one port needs a unique `name` on every port. A named `targetPort` refers to the container port with that name, and the EndpointSlice controller resolves it to a number for each pod. `sessionAffinity: ClientIP` makes kube-proxy send the connections of one client IP address to the same pod until the timeout passes.

Save this as `service-probe.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe
  namespace: starfleet-084-010-02-01
spec:
  selector:
    app: probe
  sessionAffinity: ClientIP
  sessionAffinityConfig:
    clientIP:
      timeoutSeconds: 600
  ports:
  - name: http
    port: 80
    targetPort: http
  - name: metrics
    port: 9797
    targetPort: metrics
```

Apply it:

```sh
kubectl apply -f service-probe.yaml
```

Then check the result. The EndpointSlice now lists the port `http` as 9898 and the port `metrics` as 9797:

```sh
kubectl -n starfleet-084-010-02-01 get endpointslices -l kubernetes.io/service-name=probe -o jsonpath='{.items[*].ports}{"\n"}'
```

## Step 3: create the NodePort Service with a local policy (check `probe-node-local`)

`externalTrafficPolicy: Local` tells kube-proxy to send traffic that arrives on a node port only to pods on that same node. kube-proxy then does not rewrite the source address, so the pod sees the real client address. Save this as `service-probe-node.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe-node
  namespace: starfleet-084-010-02-01
spec:
  type: NodePort
  externalTrafficPolicy: Local
  selector:
    app: probe
  ports:
  - port: 80
    targetPort: http
```

Apply it:

```sh
kubectl apply -f service-probe-node.yaml
```

The control plane picks a free node port from 30000 to 32767, because the task does not name one.

## Step 4: test the Services (all checks)

Call both ports from `shuttle`, then read the fields of the two Services:

```sh
kubectl -n starfleet-084-010-02-01 exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe:80/healthz
kubectl -n starfleet-084-010-02-01 exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe:9797/metrics
kubectl -n starfleet-084-010-02-01 get service probe -o jsonpath='{.spec.sessionAffinity} {.spec.sessionAffinityConfig.clientIP.timeoutSeconds}{"\n"}'
kubectl -n starfleet-084-010-02-01 get service probe-node -o jsonpath='{.spec.type} {.spec.externalTrafficPolicy}{"\n"}'
```

Both `curl` commands must print `200`. The third command must print `ClientIP 600` and the last one `NodePort Local`.

## Step 5: submit

When `astrona submit --watch` shows every check passing, stop it and run `astrona submit`. This grades the lab for real, ends the attempt and removes the lab.

## Common pitfalls

> [!WARNING]
> A Service with two ports needs a name on each port. The API server rejects a Service where one of several ports has no name.
>
> Write `targetPort: http`, not `targetPort: 9898`. The number works today, but the task asks for the name, and the name keeps working when the container port number changes.
>
> Set `timeoutSeconds` under `sessionAffinityConfig.clientIP`. Without it the timeout stays at the default of 10800 seconds.
