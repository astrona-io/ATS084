# Topology Aware Routing

In a cluster that spans several zones, a connection to a Service can cross from one zone to another. That adds delay, and many cloud providers charge for traffic between zones. The `Local` traffic policies keep traffic on one node, but they drop it when that node has no endpoint. Topology-aware routing sits between the two: it prefers endpoints close to the client and still uses the others when no close endpoint exists.

This part explains the Service field `trafficDistribution`, the older annotation `service.kubernetes.io/topology-mode`, the hints that both write into EndpointSlices, and how they combine with the traffic policies.

## Zones and the zone of an endpoint

A zone is a failure domain, such as one data centre of a cloud region. Kubernetes reads it from the node label `topology.kubernetes.io/zone`, which cloud providers set on every node. The EndpointSlice controller copies the zone of each pod's node into the `zone` field of its endpoint.

The playground nodes carry the labels `zone-a` (control plane) and `zone-b` (worker). Read them and the zone of each endpoint of `probe`:

```sh
kubectl get nodes -L topology.kubernetes.io/zone
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe -o jsonpath='{range .items[*].endpoints[*]}{.addresses[0]} {.nodeName} {.zone}{"\n"}{end}'
```

Each line shows a pod address, the node of the pod and the zone of that node. A zone alone changes nothing: kube-proxy still spreads traffic over all endpoints until the Service asks for a preference.

## trafficDistribution

`spec.trafficDistribution` is a Service field that states a preference for nearby endpoints. In Kubernetes v1.37 it accepts these values:

- `PreferSameZone`: prefer endpoints in the zone of the client. If the zone of the client has no endpoint, use all endpoints in the cluster.
- `PreferSameNode`: prefer endpoints on the node of the client. If that node has none, prefer the same zone, and then use the whole cluster.
- `PreferClose`: the older name of `PreferSameZone`, which still works but is deprecated.

With no value, kube-proxy spreads traffic evenly over all ready endpoints. The field became generally available in v1.33, and `PreferSameZone` and `PreferSameNode` became generally available in v1.35.

The preference works in two steps, done by two components. The EndpointSlice controller writes a hint into each endpoint: `hints.forZones` with the zone of the endpoint for `PreferSameZone`, and `hints.forNodes` with its node for `PreferSameNode`. kube-proxy on each node then reads the hints and keeps only the endpoints whose hint matches its own zone or node, unless that leaves none.

![Diagram: the EndpointSlice controller writes a forZones hint on each endpoint, and kube-proxy in zone-b keeps only the endpoints hinted for zone-b](images/topology-hints.svg)

The drawing shows who writes the hints and who reads them.

Save this as `service-probe-zone.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe-zone
  namespace: starfleet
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
kubectl apply -f service-probe-zone.yaml
```

Then check the result. Each endpoint now has a hint that names its own zone:

```sh
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe-zone -o jsonpath='{range .items[*].endpoints[*]}{.addresses[0]} {.zone} {.hints.forZones[*].name}{"\n"}{end}'
```

For `PreferSameNode`, read `{.hints.forNodes[*].name}` in the same way; each hint names the node of the endpoint.

## Topology Aware Routing with the annotation

Before `trafficDistribution` existed, Kubernetes offered Topology Aware Routing through the annotation `service.kubernetes.io/topology-mode: Auto` on a Service. It also writes `forZones` hints, but it hands out endpoints in proportion to the CPU that the nodes of each zone can give to pods (allocatable CPU). A zone with more CPU gets more endpoints in its hints, even endpoints from another zone. The upstream documentation recommends at least three endpoints per zone for this to work well.

```yaml
metadata:
  annotations:
    service.kubernetes.io/topology-mode: Auto
```

The EndpointSlice controller applies safeguards. It writes no hints at all when:

- there are fewer endpoints than zones;
- it cannot give every zone a balanced share of endpoints;
- a node has no `topology.kubernetes.io/zone` label or does not report allocatable CPU.

The controller ignores nodes that are not ready and nodes labelled as control-plane nodes, and it does not look at taints and tolerations. kube-proxy has its own safeguards: if any endpoint has no zone hint, or no hint names the zone of kube-proxy's node, it uses all endpoints.

When the annotation is set to `Auto`, it takes precedence over `trafficDistribution`. The annotation may be deprecated in a future release, so new Services should use the field. `PreferSameZone` is also easier to predict: each endpoint is hinted for its own zone, with no balancing by CPU.

## How the preferences meet the traffic policies

The traffic policies are rules, and `trafficDistribution` is a preference. When a policy is `Local`, it takes precedence for that kind of traffic. `internalTrafficPolicy: Local` decides for traffic from pods, and `externalTrafficPolicy: Local` decides for traffic from outside the cluster. When the policy is `Cluster` or not set, `trafficDistribution` guides the choice. The annotation follows the same rule: kube-proxy does not use zone hints when `internalTrafficPolicy` is `Local`.

Here is a typical design. A cache that runs as a DaemonSet uses `internalTrafficPolicy: Local`, because each client must reach the copy on its own node. A normal backend Deployment that spans zones uses `trafficDistribution: PreferSameZone`, which saves traffic between zones and still answers when one zone loses its pods.

## Limits of zone preferences

A preference keeps traffic in a zone even when that zone is overloaded. If one zone has many clients and few endpoints, those endpoints get most of the load. Spread the pods of the Deployment across zones, for example with topology spread constraints, before you turn on a zone preference.

You now know how a Service can prefer the zone or node of its client, which component writes the hints and which component uses them. Together with the port fields and the traffic policies, you can now control both where a connection is addressed and which endpoint takes it.

## Common pitfalls

> [!WARNING]
> Remove the annotation `service.kubernetes.io/topology-mode: Auto` when you move a Service to `trafficDistribution`. The annotation takes precedence over the field.
>
> `internalTrafficPolicy: Local` takes precedence over `trafficDistribution` for traffic from pods, and it drops traffic instead of falling back.
>
> No hints appear when the nodes have no zone label. With the annotation, the safeguards also remove all hints when there are fewer endpoints than zones or the endpoints cannot be balanced.
>
> `PreferClose` still works but is the deprecated name. Write `PreferSameZone` in new Services.
