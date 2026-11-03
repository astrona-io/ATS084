---
draft: true
exam_objectives:
- Managing Traffic with the Gateway API (Gateway, HTTPRoutes)
---
# Listeners, Route Attachment And References

A route does nothing until it attaches to a listener of a Gateway. The attachment is a two-sided agreement: the route asks to attach and the Gateway must allow it. This part explains both sides, the objects that cross namespaces, and how Envoy Gateway turns the result into a running proxy.

## Listeners

A listener is one entry in `spec.listeners` of a Gateway. It describes a socket that the data plane opens.

| Field | Meaning |
| --- | --- |
| `name` | A name that is unique inside the Gateway. Routes can refer to it |
| `port` | The port that accepts traffic |
| `protocol` | `HTTP`, `HTTPS`, `TLS`, `TCP` or `UDP` |
| `hostname` | Optional. Only requests for this name, or a name with a leading wildcard, are handled |
| `tls` | Settings for `HTTPS` and `TLS`: the mode and the certificate Secrets |
| `allowedRoutes` | Which routes may attach to this listener |

Two listeners of one Gateway must differ in port, protocol or hostname, so that the data plane can tell them apart. A listener with a hostname handles only matching requests. A listener without a hostname handles every hostname on its port.

For `HTTPS`, the Gateway terminates TLS. The listener refers to a Secret of type `kubernetes.io/tls` by `tls.certificateRefs`. The Secret must be in the namespace of the Gateway unless a ReferenceGrant allows another namespace.

## Attachment from the route side

A route chooses its parents with `spec.parentRefs`:

```yaml
spec:
  parentRefs:
  - name: edge
    namespace: starfleet
    sectionName: http
```

`name` is the Gateway. `namespace` defaults to the namespace of the route. `sectionName` names one listener, and `port` can select a listener by port. Without either, the route tries every listener of the Gateway. A route can list several parents, and it then attaches to each one separately.

## Attachment from the Gateway side

The Gateway side is `allowedRoutes` on each listener. It has two selectors.

- `namespaces.from` is `Same`, `All` or `Selector`. `Same` is the default and allows only routes from the namespace of the Gateway. `All` allows every namespace. `Selector` allows the namespaces that match a label selector in `namespaces.selector`.
- `kinds` limits the route kinds. Without it, the listener allows the kinds that suit its protocol, such as HTTPRoute for `HTTP`.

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
```

A route in a namespace without the label `gateway-access: allowed` is not attached to this listener. This is how an operator shares one Gateway among teams and still controls who may use it.

## The attachment result

The controller writes the result into `status.parents` of the route. Each parent entry has conditions:

| Condition | Reason examples | Meaning |
| --- | --- | --- |
| `Accepted` True | `Accepted` | The route is attached |
| `Accepted` False | `NotAllowedByListeners` | The `allowedRoutes` of the listener do not allow this route |
| `Accepted` False | `NoMatchingListenerHostname` | No listener hostname fits the hostnames of the route |
| `Accepted` False | `NoMatchingParent` | The `sectionName` or `port` matches no listener |

The reasons are fixed strings of the API, so a script can test them. A route that is not accepted gets no traffic, even if its backends are healthy.

## Cross-namespace references

By default an object may refer only to targets in its own namespace. A route can list a backend with `namespace` set to another namespace, and a Gateway listener can refer to a Secret in another namespace. The target namespace must agree. It agrees with a ReferenceGrant created in the target namespace:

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

The grant lives in `starfleet`, the namespace of the Service. It says that HTTPRoutes in `outpost` may refer to Services in `starfleet`. The owner of the target decides, so a developer cannot reach into another namespace by writing a reference alone. Without the grant, the route stays accepted, but the condition `ResolvedRefs` is False with the reason `RefNotPermitted`, and requests to that backend fail.

The attachment between a route and a Gateway in another namespace does not use a ReferenceGrant. It uses `allowedRoutes`, because the Gateway owner controls it.

## How Envoy Gateway builds the data plane

Envoy Gateway is a controller that follows these steps:

1. It reads the GatewayClass, Gateways, routes, Services and EndpointSlices through the Kubernetes API.
2. It translates them into an internal model of listeners, routes and clusters of endpoints.
3. For each Gateway it starts an Envoy proxy Deployment and a Service in `envoy-gateway-system`. The Service carries the labels `gateway.envoyproxy.io/owning-gateway-name` and `gateway.envoyproxy.io/owning-gateway-namespace`.
4. It sends the model to the proxies as configuration over the xDS protocol, which is the API that Envoy uses to receive dynamic configuration.

The proxy sends requests directly to Pod endpoints from the EndpointSlices. It does not go through the cluster IP of the backend Service or through kube-proxy. The Service object is the way to name a set of endpoints.

## Try it

Find the proxy Service of the Gateway `edge` and request the route from the client Pod. Use the Host header, because the route matches on a hostname:

```sh
svc=$(kubectl -n envoy-gateway-system get svc -l gateway.envoyproxy.io/owning-gateway-name=edge,gateway.envoyproxy.io/owning-gateway-namespace=starfleet -o jsonpath='{.items[0].metadata.name}')
kubectl -n starfleet exec shuttle -- curl -s -m 5 -H 'Host: web.lab.test' http://$svc.envoy-gateway-system/
kubectl -n starfleet get httproute web -o jsonpath='{range .status.parents[0].conditions[*]}{.type}={.status} {.reason}{"\n"}{end}'
```

The first command stores the name of the proxy Service. The second request reaches the proxy, which matches the host and sends the request to a `web-blue` Pod. The third prints the attachment conditions of the route.

## Common mistakes

- Putting a route in a namespace that the listener does not allow. The route shows `NotAllowedByListeners`.
- Giving a route hostnames that do not fit the hostname of the listener.
- Expecting a cross-namespace backend to work without a ReferenceGrant in the namespace of the Service.
- Creating the ReferenceGrant in the namespace of the route instead of the namespace of the target.
- Sending a request without the Host header and wondering why a hostname route returns no match.
