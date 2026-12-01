# Listeners, Route Attachment And References

A route does nothing until it attaches to a listener of a Gateway. Attachment needs agreement from both sides: the route asks to attach, and the listener must allow it. This part explains both sides, the permission that a reference into another namespace needs, and how Envoy Gateway turns the result into a running proxy.

## Listeners

A listener is one entry in `spec.listeners` of a Gateway. It describes a port that the data plane opens and the traffic it accepts there. These are its fields:

| Field | Meaning |
| --- | --- |
| `name` | A name that is unique inside the Gateway. Routes can select the listener by this name |
| `port` | The port that accepts traffic |
| `protocol` | `HTTP`, `HTTPS`, `TLS`, `TCP` or `UDP` |
| `hostname` | Optional. The listener handles only requests for this name, or for names that match a leading wildcard such as `*.lab.test` |
| `tls` | Settings for `HTTPS` and `TLS`: the mode and, when the Gateway ends the TLS connection, the certificate Secrets |
| `allowedRoutes` | Which routes may attach to this listener |

Two listeners of one Gateway must differ in port, protocol or hostname, so that the data plane can tell them apart. A listener without a hostname handles every hostname on its port. An `HTTPS` listener ends the TLS connection at the Gateway with a certificate from a Secret; this section does not cover certificates.

## Attachment from the route side

A route chooses its parent Gateways with `spec.parentRefs`. This is the route side of the agreement:

```yaml
spec:
  parentRefs:
  - name: edge
    namespace: starfleet
    sectionName: http
```

`name` is the Gateway. `namespace` defaults to the namespace of the route. `sectionName` selects one listener by its name, and `port` selects the listeners on one port. With both, a listener must match both. With neither, the route asks to attach to every listener of the Gateway that allows it. A route can list several parents, and it attaches to each one separately.

## Attachment from the Gateway side

The Gateway side of the agreement is `allowedRoutes` on each listener. It answers two questions: from which namespaces, and of which kinds.

- `namespaces.from` is `Same`, `All` or `Selector`. `Same` is the default and allows only routes from the namespace of the Gateway. `All` allows every namespace. `Selector` allows the namespaces whose labels match `namespaces.selector`.
- `kinds` limits the route kinds. Without it, the listener allows the kinds that fit its protocol; an `HTTP` listener allows HTTPRoute and GRPCRoute.

The listener below allows HTTPRoutes from any namespace that carries the label `gateway-access: allowed`, and nothing else:

```yaml
listeners:
- name: http
  protocol: HTTP
  port: 80
  allowedRoutes:
    namespaces:
      from: Selector
      selector:
        matchLabels:
          gateway-access: allowed
    kinds:
    - kind: HTTPRoute
```

This is how a cluster operator shares one Gateway with many teams and still controls who may use it. A developer who can create routes still cannot attach them to a listener that does not allow their namespace.

![Diagram: a route attaches only when its parentRefs point to the listener and the listener's allowedRoutes allow the route; a reference to a Service in another namespace also needs a ReferenceGrant there](images/attachment-and-references.svg)

The diagram shows the two separate permissions: `allowedRoutes` lets a route attach to the Gateway, and a ReferenceGrant lets a route use a Service in another namespace.

## The attachment result

The controller writes the result into `status.parents` of the route, one entry per parent Gateway. Each entry has the conditions `Accepted` and `ResolvedRefs`, and the reason says why a condition is `False`:

| Condition | Reason | Meaning |
| --- | --- | --- |
| `Accepted` `True` | `Accepted` | The route is attached |
| `Accepted` `False` | `NotAllowedByListeners` | The `allowedRoutes` of the listener do not allow this route |
| `Accepted` `False` | `NoMatchingListenerHostname` | No listener hostname fits the hostnames of the route |
| `Accepted` `False` | `NoMatchingParent` | The `sectionName` or `port` matches no listener |

The reasons are fixed strings of the API, so every conforming controller uses them and a script can test them. A route that is not accepted gets no traffic, even when its backends are healthy.

You can see a refused route in the playground. The listener `http` of `edge` keeps the default `from: Same`, so a route in another namespace must be refused. Create the namespace `outpost`:

```sh
kubectl create namespace outpost
```

Save this as `httproute-outpost-web.yaml`:

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: outpost-web
  namespace: outpost
spec:
  parentRefs:
  - name: edge
    namespace: starfleet
    sectionName: http
  hostnames:
  - outpost.lab.test
  rules:
  - backendRefs:
    - name: web-green
      namespace: starfleet
      port: 9898
```

Apply it:

```sh
kubectl apply -f httproute-outpost-web.yaml
```

Then check the result:

```sh
kubectl -n outpost get httproute outpost-web -o jsonpath='{range .status.parents[0].conditions[*]}{.type}={.status} {.reason}{"\n"}{end}'
```

`Accepted` is `False` with the reason `NotAllowedByListeners`: Envoy Gateway read the listener and refused the route. The route also has a second problem, a reference to a Service in another namespace, which the next section explains.

## Cross-namespace references

By default an object may refer only to targets in its own namespace. A route can name a backend with `namespace` set to another namespace, but the namespace of the target must agree. It agrees with a ReferenceGrant, an object created in the namespace of the target:

```yaml
apiVersion: gateway.networking.k8s.io/v1beta1
kind: ReferenceGrant
metadata:
  name: allow-routes-from-outpost
  namespace: starfleet
spec:
  from:
  - group: gateway.networking.k8s.io
    kind: HTTPRoute
    namespace: outpost
  to:
  - group: ""
    kind: Service
```

The grant lives in `starfleet`, the namespace of the Service. It says that HTTPRoutes in `outpost` may refer to Services in `starfleet`; the group `""` is the core API group, the group of Services. A `name` in `to` would limit the grant to one Service. The owner of the target decides, so a developer cannot reach into another namespace by writing a reference alone. Gateway API 1.6.1 serves ReferenceGrant as `v1beta1` and as `v1`.

Without the grant, a route can still be accepted, but its condition `ResolvedRefs` is `False` with the reason `RefNotPermitted`, and requests to that backend fail with the status 500. Attachment to a Gateway in another namespace never uses a ReferenceGrant: the Gateway owner controls it with `allowedRoutes`. A cross-namespace route that also uses a cross-namespace Service therefore needs both permissions. Remove the test namespace before you go on:

```sh
kubectl delete namespace outpost
```

## How Envoy Gateway builds the data plane

Envoy Gateway is the controller in the playground. It works in four steps:

1. It reads the GatewayClass, the Gateways, the routes, the Services and the EndpointSlices through the Kubernetes API.
2. It translates them into an internal model of listeners, routes and groups of endpoints.
3. For each Gateway it runs an Envoy proxy Deployment and a Service in `envoy-gateway-system`. The Service carries the labels `gateway.envoyproxy.io/owning-gateway-name` and `gateway.envoyproxy.io/owning-gateway-namespace`.
4. It sends the model to the proxies over xDS, the API that Envoy uses to receive configuration while it runs.

The proxy sends each request straight to a pod address that it read from the EndpointSlices. It does not use the cluster IP address of the backend Service or kube-proxy; the Service only names a set of endpoints.

Now send a request through the proxy. Find the proxy Service of `edge` by its labels and keep its name in a variable:

```sh
PROXY_SERVICE=$(kubectl -n envoy-gateway-system get service -l gateway.envoyproxy.io/owning-gateway-name=edge,gateway.envoyproxy.io/owning-gateway-namespace=starfleet -o jsonpath='{.items[0].metadata.name}')
kubectl -n starfleet exec shuttle -- curl -s -m 5 -H 'Host: web.lab.test' "http://$PROXY_SERVICE.envoy-gateway-system/"
```

The `shuttle` pod sends the request to the proxy Service. The Envoy proxy matches the Host header `web.lab.test` to the HTTPRoute `web` and forwards the request to a `web-blue` pod, so the answer contains `blue-backend`. The Host header matters: the proxy picks the route by hostname.

You now know how a route and a listener agree, how a ReferenceGrant allows a reference into another namespace, and how the controller builds the proxy. What is still open is what a route can do with a request once it is attached.

## Common pitfalls

> [!WARNING]
> - **Putting a route in a namespace that the listener does not allow.** The route shows `NotAllowedByListeners`.
> - **Giving a route hostnames that do not fit the listener hostname.** The route shows `NoMatchingListenerHostname`.
> - **Expecting a cross-namespace backend to work without a ReferenceGrant.** `ResolvedRefs` stays `False` with `RefNotPermitted`.
> - **Creating the ReferenceGrant in the namespace of the route.** The grant belongs to the namespace of the target.
> - **Sending a request without the Host header.** The proxy finds no route for the hostname and answers 404.
