---
draft: true
exam_objectives:
- Configuring L4 Services
---
# Traffic Policies And Session Affinity

By default a connection to a Service can go to any ready endpoint in the cluster. That is simple, but it can add a network hop, hide the source address of a client, or send one client to a different Pod on every connection. This part explains the Service fields that narrow the choice and what each of them costs.

## externalTrafficPolicy

`externalTrafficPolicy` applies to traffic that enters through a node port or a load balancer. The default value is `Cluster`. A node that receives the connection may send it to a Pod on any node. To do so, it rewrites the source address to its own address (source network address translation, SNAT), so the reply returns through the same node. The Pod then sees the node address as the client address.

The value `Local` tells the node to use only endpoints on that same node. The node does not rewrite the source address, so the Pod sees the real client address. The cost is that a node with no local ready endpoint drops the connection. A load balancer must therefore check each node before it sends traffic there, and Kubernetes provides a `healthCheckNodePort` for this on LoadBalancer Services.

```yaml
spec:
  type: NodePort
  externalTrafficPolicy: Local
  selector:
    app: probe
  ports:
  - port: 9898
    targetPort: 9898
```

With `Local`, the spread of load follows the placement of the Pods. If node A has one Pod and node B has three, and the load balancer sends the same share to both nodes, the single Pod on node A receives half of all traffic.

## internalTrafficPolicy

`internalTrafficPolicy` applies to traffic from Pods inside the cluster to the cluster IP. The default is `Cluster`. The value `Local` restricts the connection to endpoints on the node of the client. If the node has no ready local endpoint, the connection fails and is not sent to another node.

This is useful for a per-node agent, such as a logging collector run as a DaemonSet, where a Pod must talk to the agent on its own node. It is a risk for a normal Deployment, because the Pods may not exist on every node.

```sh
kubectl -n starfleet patch service probe --type merge -p '{"spec":{"internalTrafficPolicy":"Local"}}'
```

## trafficDistribution

`trafficDistribution` is a softer hint. The value `PreferClose` asks the implementation to prefer endpoints in the same zone as the client, and to use other endpoints when none are available. Unlike `Local`, it does not drop traffic. The hint depends on the zone information of the endpoints, which comes from the topology labels of the nodes. A cluster without zone labels, such as a default kind cluster, gives the implementation nothing to compare. The field is a preference, and an implementation may ignore it.

```yaml
spec:
  trafficDistribution: PreferClose
```

## Session affinity

Session affinity keeps the connections of one client on one Pod. The default is `None`. With `sessionAffinity: ClientIP`, the node rules choose the Pod from the source IP address of the client, and they keep the choice for a timeout. The timeout is set in `sessionAffinityConfig.clientIP.timeoutSeconds`, and the default is 10800 seconds, which is three hours.

```yaml
spec:
  sessionAffinity: ClientIP
  sessionAffinityConfig:
    clientIP:
      timeoutSeconds: 600
  selector:
    app: probe
  ports:
  - port: 9898
```

The affinity is a layer 4 feature. It knows the source IP address, but it does not know cookies or HTTP headers. It is also bound to the address that the node sees. If clients sit behind a NAT device, they share one address and they all go to one Pod. With `externalTrafficPolicy: Cluster`, the address that the Pod sees is rewritten, but the choice is made before the rewrite, so affinity still works on the original source address.

## Try it

Turn on client IP affinity for `probe` and call it several times from `shuttle`. The podinfo server returns its Pod name in the JSON body field `hostname`.

<!-- astrona:playground:renew -->

```sh
kubectl -n starfleet patch service probe --type merge -p '{"spec":{"sessionAffinity":"ClientIP"}}'
for i in 1 2 3 4 5 6; do kubectl -n starfleet exec shuttle -- curl -s -m 5 http://probe:9898/ | grep hostname; done
```

All six answers should name one Pod. Turn the affinity off again and repeat the loop.

```sh
kubectl -n starfleet patch service probe --type merge -p '{"spec":{"sessionAffinity":"None"}}'
for i in 1 2 3 4 5 6; do kubectl -n starfleet exec shuttle -- curl -s -m 5 http://probe:9898/ | grep hostname; done
```

Without affinity the answers can name both Pods. A new connection picks an endpoint at random, so a short run can still show one name. Run the loop more times before you decide.

## Choosing a policy

Use `externalTrafficPolicy: Local` when the application needs the real client address, and make sure the load balancer checks the nodes. Use `internalTrafficPolicy: Local` only for per-node services. Use `trafficDistribution: PreferClose` to reduce cross-zone traffic when zones are labelled. Use `ClientIP` affinity only when the application needs it, and prefer a design where any Pod can serve any request.

Each field changes the set of endpoints or the choice among them, and none of them changes the Service address. When a Service behaves differently from clients on different nodes, read these fields first.

## Common pitfalls

> [!WARNING]
> `externalTrafficPolicy: Local` and `internalTrafficPolicy: Local` do not fall back to other nodes. A node without a local ready endpoint drops the connection. Also, `sessionAffinity: ClientIP` is not a guarantee: when the endpoint list changes or the timeout passes, a client can move to a different Pod.
