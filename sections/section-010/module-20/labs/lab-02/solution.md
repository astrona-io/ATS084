# Keep Service Traffic Close To The Client — Solution

You solve this lab with one annotation change and three Service files. Keep `astrona submit --watch` running in a second terminal: it grades the lab again and again while you work and records nothing. Each check below turns green as you finish its task.

## Step 1: look at the starting state

Read the zone labels of the nodes, the Service `probe` and the endpoints of its EndpointSlice:

```sh
kubectl get nodes -L topology.kubernetes.io/zone
kubectl -n starfleet-084-010-02-02 get pods -o wide
kubectl -n starfleet-084-010-02-02 get service probe -o yaml
kubectl -n starfleet-084-010-02-02 get endpointslices -l kubernetes.io/service-name=probe -o yaml
```

The worker node is in `zone-b`, and both `probe` pods and `shuttle` run on it. Each endpoint in the EndpointSlice has a `zone` field, which the EndpointSlice controller copies from the label of the pod's node. The Service carries `service.kubernetes.io/topology-mode: Auto` and has no `trafficDistribution` field.

## Step 2: move probe to trafficDistribution (check `probe-same-zone`)

When the topology-mode annotation is `Auto`, it takes precedence over `trafficDistribution`, so remove it first. The trailing minus sign removes an annotation:

```sh
kubectl -n starfleet-084-010-02-02 annotate service probe service.kubernetes.io/topology-mode-
```

`trafficDistribution: PreferSameZone` asks the EndpointSlice controller to give each endpoint a hint for its own zone. kube-proxy then sends a client to endpoints in the client's zone and uses all endpoints only when its zone has none. Save this as `service-probe.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe
  namespace: starfleet-084-010-02-02
spec:
  trafficDistribution: PreferSameZone
  selector:
    app: probe
  ports:
  - name: http
    port: 9898
    targetPort: http
```

Apply it:

```sh
kubectl apply -f service-probe.yaml
```

## Step 3: read the zone hints (check `probe-zone-hints`)

The EndpointSlice controller writes the hints, not you. Read them back:

```sh
kubectl -n starfleet-084-010-02-02 get endpointslices -l kubernetes.io/service-name=probe -o jsonpath='{range .items[*].endpoints[*]}{.addresses[0]} {.zone} {.hints.forZones[*].name}{"\n"}{end}'
```

Each line must show a pod address, then `zone-b` twice: once as the zone of the endpoint and once as its hint. If the hint is missing, check that the annotation is gone and that `trafficDistribution` is set.

## Step 4: prefer the client's node (check `probe-same-node`)

`PreferSameNode` asks for endpoints on the same node as the client. The EndpointSlice controller writes a `forNodes` hint with the node name of each endpoint. When the client's node has no endpoint, kube-proxy falls back to the same zone, and then to the whole cluster. Save this as `service-probe-nearby.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe-nearby
  namespace: starfleet-084-010-02-02
spec:
  trafficDistribution: PreferSameNode
  selector:
    app: probe
  ports:
  - name: http
    port: 9898
    targetPort: http
```

Apply it:

```sh
kubectl apply -f service-probe-nearby.yaml
```

## Step 5: keep pod traffic on the node (check `probe-local`)

`trafficDistribution` is only a preference. `internalTrafficPolicy: Local` is a rule: kube-proxy sends traffic from pods only to endpoints on the client's node, and drops it when that node has none. Save this as `service-probe-local.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe-local
  namespace: starfleet-084-010-02-02
spec:
  internalTrafficPolicy: Local
  selector:
    app: probe
  ports:
  - name: http
    port: 9898
    targetPort: http
```

Apply it:

```sh
kubectl apply -f service-probe-local.yaml
```

## Step 6: test the Services (all checks)

Read the node hints of `probe-nearby`, then call `probe` and `probe-local` from `shuttle`:

```sh
kubectl -n starfleet-084-010-02-02 get endpointslices -l kubernetes.io/service-name=probe-nearby -o jsonpath='{range .items[*].endpoints[*]}{.nodeName} {.hints.forNodes[*].name}{"\n"}{end}'
kubectl -n starfleet-084-010-02-02 exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe:9898/healthz
kubectl -n starfleet-084-010-02-02 exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe-local:9898/healthz
```

Each line of the first command must show the same node name twice. Both `curl` commands must print `200`; `probe-local` answers because `shuttle` runs on the same node as the `probe` pods.

## Step 7: submit

When `astrona submit --watch` shows every check passing, stop it and run `astrona submit`. This grades the lab for real, ends the attempt and removes the lab.

## Common pitfalls

> [!WARNING]
> Do not leave the annotation `service.kubernetes.io/topology-mode: Auto` on `probe`. It takes precedence over `trafficDistribution`, and the task asks you to remove it.
>
> Do not use `internalTrafficPolicy: Local` for `probe` or `probe-nearby`. When `internalTrafficPolicy` is `Local`, it takes precedence over `trafficDistribution`, and a client on a node without endpoints gets no answer.
>
> `PreferClose` is the older name of `PreferSameZone`. The task asks for the field values `PreferSameZone` and `PreferSameNode`.
