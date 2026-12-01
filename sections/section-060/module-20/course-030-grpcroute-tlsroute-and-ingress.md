# GRPCRoute, TLSRoute And Ingress

Not every request that reaches a cluster is a plain HTTP call that the Gateway may read. Some clients use gRPC, a protocol for calling methods on a remote service. Some send encrypted traffic that must reach the backend still encrypted. And many clusters still run the older Ingress object. This part shows how the Gateway API handles gRPC with a GRPCRoute and encrypted passthrough with a TLSRoute, and how an Ingress maps onto a Gateway and an HTTPRoute when you migrate.

## GRPCRoute

gRPC is a protocol in which a client calls a named method of a named service, for example the method `Echo` of the service `echo.EchoService`. Each call travels as an HTTP/2 request to the path `/<service>/<method>`. A GRPCRoute is the route kind for these calls. It attaches to an `HTTP` or `HTTPS` listener, like an HTTPRoute, but its matches name a service and a method instead of a path.

The `web-blue` pods in the playground also serve gRPC on port 9999, and the Service `web-grpc` exposes that port. The podinfo gRPC server offers, among others, the service `echo.EchoService` with the method `Echo`. The route below sends only that method to `web-grpc`.

Save this as `grpcroute-web-grpc.yaml`:

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: GRPCRoute
metadata:
  name: web-grpc
  namespace: starfleet
spec:
  parentRefs:
  - name: edge
    sectionName: http
  hostnames:
  - grpc.lab.test
  rules:
  - matches:
    - method:
        service: echo.EchoService
        method: Echo
    backendRefs:
    - name: web-grpc
      port: 9999
```

Apply it:

```sh
kubectl apply -f grpcroute-web-grpc.yaml
```

Then check the result:

```sh
kubectl -n starfleet get grpcroute web-grpc -o jsonpath='{range .status.parents[0].conditions[*]}{.type}={.status} {.reason}{"\n"}{end}'
```

Envoy Gateway writes the same two conditions as for an HTTPRoute, and both `Accepted` and `ResolvedRefs` must be `True`. The playground has no gRPC client, so the status is the evidence that the controller took the route.

A GRPCRoute match has these parts:

- `method.service` and `method.method` name the gRPC service and method. At least one of them must be set. With only `service`, the rule matches every method of that service.
- `method.type` is `Exact` by default; `RegularExpression` depends on the controller.
- `headers` matches gRPC metadata, which travels as HTTP/2 headers.
- A rule without `matches` takes every call.

GRPCRoute is `v1` in the standard channel. Choose its hostnames with care. When an HTTPRoute and a GRPCRoute on the same listener claim the same hostname, the controller accepts only one of them: the older route, or the first in alphabetical order of `namespace/name`. The other route gets `Accepted` `False`. Give gRPC its own hostname, as the route above does with `grpc.lab.test`.

## TLSRoute and passthrough

Some traffic must stay encrypted until it reaches the backend, for example when the backend must hold its own certificate. Transport Layer Security (TLS) is the protocol that encrypts the connection. The Gateway then cannot read HTTP headers or paths, because they are inside the encrypted stream. What it can read is the Server Name Indication (SNI): the hostname that the client sends in clear text at the start of the TLS handshake.

A TLSRoute routes connections by that hostname. It pairs with a listener of protocol `TLS` in passthrough mode:

```yaml
listeners:
- name: tls-passthrough
  protocol: TLS
  port: 443
  hostname: "*.lab.test"
  tls:
    mode: Passthrough
```

The route sends the whole encrypted connection to one backend:

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: TLSRoute
metadata:
  name: secure-api
  namespace: starfleet
spec:
  parentRefs:
  - name: edge
    sectionName: tls-passthrough
  hostnames:
  - api.lab.test
  rules:
  - backendRefs:
    - name: secure-api
      port: 8443
```

With `mode: Passthrough`, the Envoy proxy reads only the SNI hostname and forwards the bytes as they are; the backend ends the TLS connection with its own certificate. The listener needs no certificate. In Gateway API 1.6.1, TLSRoute is `v1` in the standard channel. Its `hostnames` field is required, because the hostname is the only thing the proxy can match, and a TLSRoute has exactly one rule. The other TLS mode, `Terminate`, ends TLS at the Gateway with a certificate; certificates are not part of this section.

## Ingress and IngressClass

An Ingress is the older Kubernetes object for HTTP routing into a cluster, in the API group `networking.k8s.io/v1`. One Ingress holds hosts, paths and backend Services. An IngressClass names the controller that handles an Ingress, through `spec.controller`, much as a GatewayClass does. An Ingress picks its class with `spec.ingressClassName`. An IngressClass with the annotation `ingressclass.kubernetes.io/is-default-class: "true"` becomes the default, and an Ingress without a class name uses it.

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: web
  namespace: starfleet
spec:
  ingressClassName: nginx
  rules:
  - host: web.lab.test
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: web-blue
            port:
              number: 9898
```

Every path needs a `pathType`. `Exact` matches one path. `Prefix` matches by path elements, like `PathPrefix` in an HTTPRoute. `ImplementationSpecific` leaves the meaning to the controller. `spec.defaultBackend` names a Service for requests that match no rule.

The Kubernetes project keeps Ingress stable but adds no new features to it; new work goes into the Gateway API. Anything beyond host, path and Service, such as redirects, rewrites, header changes or weights, is written in annotations that each Ingress controller defines for itself. That is the portability problem that the Gateway API solves with fields that every controller reads the same way. An Ingress also does nothing without an Ingress controller: Envoy Gateway acts on Gateway API objects, so an Ingress in the playground gets no address.

## Migrating from Ingress

Migration means writing Gateway API objects that do what the Ingress did. The fields map like this:

| Ingress | Gateway API |
| --- | --- |
| IngressClass | GatewayClass |
| `spec.ingressClassName` | `spec.gatewayClassName` of a Gateway |
| The entry point the controller opens | A Gateway with an `HTTP` listener on port 80 (and an `HTTPS` listener for the `tls` section) |
| `rules[].host` | `hostnames` of an HTTPRoute |
| `pathType: Prefix` | `path.type: PathPrefix` |
| `pathType: Exact` | `path.type: Exact` |
| `pathType: ImplementationSpecific` | The type that matches what the old controller did, often `PathPrefix` or `RegularExpression` |
| `backend.service.name` and `port.number` | `backendRefs[].name` and `port` |
| `spec.defaultBackend` | A rule without matches in an HTTPRoute without hostnames |
| Controller annotations | Filters, weights and timeouts, or a policy resource of the new controller |

The Ingress above becomes one HTTPRoute with the hostname `web.lab.test` and one rule with a `PathPrefix` match on `/` and a backend `web-blue` on port 9898, attached to a Gateway whose class belongs to the new controller.

The Gateway API project provides a tool, `ingress2gateway`, that reads Ingress objects and prints matching Gateway and HTTPRoute objects. It knows the annotations of some Ingress controllers, not all of them. Treat its output as a draft: check every annotation it did not translate, apply the new objects next to the old Ingress, test them with the Host header, and only then move clients and delete the Ingress.

![Diagram: an Ingress with its class, host, path and backend, and the GatewayClass, Gateway and HTTPRoute fields each one becomes](images/ingress-to-gateway.svg)

The diagram shows how one Ingress splits into a Gateway owned by the operator and an HTTPRoute owned by the application team.

You now know how the Gateway API routes gRPC calls, how it passes encrypted connections through by hostname, and how an Ingress maps onto its objects. With these route kinds and the HTTPRoute features, you can describe most traffic that enters a cluster.

## Common pitfalls

> [!WARNING]
> - **Writing a gRPC method as a path in a GRPCRoute.** The service and the method are two separate fields, not `/echo.EchoService/Echo`.
> - **Giving an HTTPRoute and a GRPCRoute on one listener the same hostname.** Only one of them is accepted.
> - **Expecting header or path matches on a TLSRoute.** In passthrough mode the proxy sees only the SNI hostname.
> - **Leaving out `hostnames` on a TLSRoute.** The field is required.
> - **Deleting the Ingress before the new route works.** Run both side by side, test the new route, then remove the Ingress.
> - **Trusting a converted route without reading it.** Controller annotations may not have a translation; check each one.
