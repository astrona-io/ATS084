# Traffic Policies And Session Affinity

By default, a connection to a Service can go to any ready endpoint in the cluster. That is simple, but it can add a network hop, hide the address of the client, or send one client to a different pod on every connection. This part explains the Service fields that narrow the choice, and what each of them costs.

## externalTrafficPolicy

`externalTrafficPolicy` applies to traffic that enters the cluster through a node port or a load balancer. The default value is `Cluster`. kube-proxy on the node that receives the connection may send it to a pod on any node. To do that, it rewrites the source address to the address of the node (source network address translation, SNAT), so the reply comes back through the same node. The pod then sees the node address instead of the client address.

The value `Local` tells kube-proxy to use only endpoints on the node that received the connection. kube-proxy does not rewrite the source address, so the pod sees the real client address. The cost is that a node with no local ready endpoint drops the connection.

![Diagram: with externalTrafficPolicy Cluster a node forwards to a pod on another node and hides the client address; with Local a node without a local pod drops the connection](images/external-traffic-policy.svg)

The drawing compares the two values for the same connection.

A load balancer must therefore know which nodes have a local endpoint. For a LoadBalancer Service with `externalTrafficPolicy: Local`, the API server allocates a `healthCheckNodePort`. kube-proxy answers a health check on that port with success only on nodes that have a local endpoint, so the load balancer sends traffic only to those nodes.

Create a NodePort Service with the local policy. Save this as `service-probe-local-node.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe-local-node
  namespace: starfleet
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
kubectl apply -f service-probe-local-node.yaml
```

Then check the result. The first command prints the policy and the node port, and the second shows the node of each pod:

```sh
kubectl -n starfleet get service probe-local-node -o jsonpath='{.spec.externalTrafficPolicy} {.spec.ports[0].nodePort}{"\n"}'
kubectl -n starfleet get pods -l app=probe -o wide
```

In this playground both `probe` pods run on the worker node, so only the worker node answers on the node port. With `Local`, the spread of load also follows the placement of the pods. If node A has one pod and node B has three, and the load balancer sends the same share to both nodes, the single pod on node A gets half of all traffic.

## internalTrafficPolicy

`internalTrafficPolicy` applies to traffic from pods inside the cluster to the cluster IP. The default is `Cluster`. The value `Local` makes kube-proxy use only endpoints on the node of the client. If that node has no ready local endpoint, kube-proxy drops the connection; it never sends it to another node.

This is useful for a per-node agent, such as a log collector that runs as a DaemonSet, where each pod must talk to the agent on its own node. It is a risk for a normal Deployment, because its pods may not run on every node.

```sh
kubectl -n starfleet patch service probe --type merge -p '{"spec":{"internalTrafficPolicy":"Local"}}'
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe:9898/healthz
kubectl -n starfleet patch service probe --type merge -p '{"spec":{"internalTrafficPolicy":"Cluster"}}'
```

The call works here only because `shuttle` runs on the same node as the `probe` pods. The last command sets the default back.

## Session affinity

Session affinity keeps the connections of one client on one pod. The default is `None`. With `sessionAffinity: ClientIP`, kube-proxy chooses the pod from the source IP address of the client and keeps that choice for a timeout. The timeout is set in `sessionAffinityConfig.clientIP.timeoutSeconds`, and the default is 10800 seconds, which is three hours.

```yaml
spec:
  sessionAffinity: ClientIP
  sessionAffinityConfig:
    clientIP:
      timeoutSeconds: 600
```

Affinity works at layer 4. It knows the source IP address, but it does not know cookies or HTTP headers. It also uses the address that kube-proxy sees. When many clients sit behind one network address translation (NAT) device, they share one address and all go to one pod.

Turn on affinity for `probe` and call it several times from `shuttle`. The podinfo server returns its pod name in the JSON field `hostname`:

```sh
kubectl -n starfleet patch service probe --type merge -p '{"spec":{"sessionAffinity":"ClientIP"}}'
for attempt in 1 2 3 4 5 6; do kubectl -n starfleet exec shuttle -- curl -s -m 5 http://probe:9898/ | grep hostname; done
```

All six answers should name one pod. Set `sessionAffinity` back to `None` and run the loop again. The answers can then name both pods, but a new connection picks an endpoint at random, so a short run can still show one name.

## Choosing a policy

Use `externalTrafficPolicy: Local` when the application needs the real client address, and make sure the load balancer checks the nodes. Use `internalTrafficPolicy: Local` only for per-node services. Use `ClientIP` affinity only when the application needs it, and prefer a design where any pod can serve any request.

Each field narrows the set of endpoints or the choice among them, and none of them changes the Service address. Both `Local` policies are strict rules that drop traffic. The open question is how to prefer nearby endpoints without dropping anything, which is the job of topology-aware routing.

## Common pitfalls

> [!WARNING]
> `externalTrafficPolicy: Local` and `internalTrafficPolicy: Local` never fall back to another node. A node without a local ready endpoint drops the connection.
>
> `sessionAffinity: ClientIP` is not a guarantee. When the endpoint list changes or the timeout passes, a client can move to another pod.
>
> Set the timeout under `sessionAffinityConfig.clientIP.timeoutSeconds`; without it the timeout is 10800 seconds.
