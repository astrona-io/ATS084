# Roles And Resources Of The Gateway API

The Gateway API is a set of Kubernetes resource types that describe how traffic enters a cluster and which Service receives each request. It exists because one object that mixes load balancer settings with application routing is hard to share between teams. This part explains how the API splits that work, what the GatewayClass and the Gateway declare, and where the controller reports its result.

## Why the API is split

The older Ingress object holds a hostname, a path and a Service in one place. Anything beyond that goes into annotations, which are free-form key-value labels that each controller reads in its own way. Two problems follow. A team that owns an application must edit an object that also decides how the entry point works, and an Ingress written for one controller often does not work with another.

The Gateway API solves both problems with three layers, each owned by a different role:

1. The infrastructure provider defines a GatewayClass, which names a kind of entry point and the controller that runs it.
2. The cluster operator creates a Gateway from a class. The Gateway declares listeners: the ports and protocols that accept traffic.
3. The application developer creates routes, such as an HTTPRoute, which say how requests that arrive at a listener are matched and which Service receives them.

![Diagram: the GatewayClass names the controller, the Gateway uses the class and declares listeners, and routes attach to a listener and point to Services](images/resource-model.svg)

The diagram shows the chain from the class to the Service, and which role owns each object. Because each layer is a separate object, Kubernetes role-based access control (RBAC) can follow the split. A developer can be allowed to create routes in one namespace without being allowed to change a listener or a class.

## The resources

Each resource has a scope, an owner and one job. The table lists the resources that this section uses:

| Resource | Scope | Owner | What it declares |
| --- | --- | --- | --- |
| GatewayClass | Cluster | Infrastructure provider | Which controller handles Gateways of this class |
| Gateway | Namespace | Cluster operator | Listeners: port, protocol, optional hostname and TLS settings |
| HTTPRoute | Namespace | Application developer | Rules that match HTTP requests and choose backends |
| GRPCRoute, TLSRoute | Namespace | Application developer | The same idea for gRPC calls and for TLS connections |
| ReferenceGrant | Namespace | Owner of the target | Permission for objects in another namespace to refer to targets here |

The Gateway API is not part of the core Kubernetes release. Its resource types are installed as CRDs and have their own version, here Gateway API 1.6.1. The CRDs alone do nothing. A controller must watch the objects and configure a data plane, which is the software that carries the traffic. In this course the controller is Envoy Gateway, and its data plane is the Envoy proxy.

## The GatewayClass

A GatewayClass is a small, cluster-wide object. Its main field is `spec.controllerName`, a string that one controller recognizes as its own. Read the class in your playground:

```sh
kubectl get gatewayclass eg -o yaml
```

The output shows `controllerName: gateway.envoyproxy.io/gatewayclass-controller`, the name that Envoy Gateway uses. The Envoy Gateway controller watches every GatewayClass, picks the ones with its own `controllerName` and sets the condition `Accepted` on them. A class that no controller claims gets no `Accepted` condition from any controller, and Gateways that use it never become ready.

The class in the playground also has `spec.parametersRef`. It points to a controller-specific object with settings for the data plane. For Envoy Gateway this object is an EnvoyProxy resource, here `edge-proxy` in `envoy-gateway-system`, and it sets the type of every proxy Service to `ClusterIP`.

## The Gateway

A Gateway selects a class with `spec.gatewayClassName` and lists its listeners. A listener is one port and protocol on which the data plane accepts traffic. The Gateway `edge` in the playground looks like this:

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: edge
  namespace: starfleet
spec:
  gatewayClassName: eg
  listeners:
  - name: http
    protocol: HTTP
    port: 80
```

When the controller accepts a Gateway, it builds a data plane for it. Envoy Gateway creates an Envoy proxy Deployment and a Service for each Gateway in `envoy-gateway-system`. List them:

```sh
kubectl -n envoy-gateway-system get deployments,services
```

Next to the controller `envoy-gateway`, the list shows a proxy Deployment and a proxy Service whose names start with `envoy-starfleet-edge-`. Without the EnvoyProxy settings, the proxy Service would have the type `LoadBalancer`. On a cluster without a cloud load balancer, that type never gets an external address, which is why the playground uses `ClusterIP`.

## Conditions show the result

The controller reports what it did in the `status` of every object. A condition has a `type`, a `status` of `True` or `False`, a `reason` and a `message`. The table lists the conditions that matter most:

| Object | Condition | Meaning when `True` |
| --- | --- | --- |
| GatewayClass | `Accepted` | A controller claimed the class and accepts its settings |
| Gateway | `Accepted` | The controller accepts the Gateway and its listeners |
| Gateway | `Programmed` | The data plane is configured and the Gateway has an address |
| Route | `Accepted` | The route is attached to a listener of the parent Gateway |
| Route | `ResolvedRefs` | Every reference in the route points to a usable target |

Print the conditions of the Gateway `edge`, one per line:

```sh
kubectl -n starfleet get gateway edge -o jsonpath='{range .status.conditions[*]}{.type}={.status} {.reason}{"\n"}{end}'
```

Both `Accepted` and `Programmed` are `True` in the running playground. When something does not work, these conditions are the first place to look, because the controller writes the answer there, not in the object you applied.

## Standard and experimental channels

The Gateway API project ships its CRDs in two channels. The standard channel holds stable resources and fields: GatewayClass, Gateway, HTTPRoute, GRPCRoute, ReferenceGrant and, in version 1.6.1, TLSRoute. The experimental channel adds resources and fields that may still change, such as TCPRoute and UDPRoute. A cluster has one set of CRDs at a time. When only the standard CRDs are installed, the API server rejects or drops a field that exists only in the experimental channel.

The Envoy Gateway Helm chart that this course installs includes the Gateway API CRDs. The bundled definitions come from the experimental channel of version 1.6.1, so they also contain every standard resource.

You now know which object each role owns, how a class finds its controller and where the controller writes its result. The open question is how a route joins a Gateway, and how the Gateway decides which routes it accepts.

## Common pitfalls

> [!WARNING]
> - **Creating a Gateway without a controller.** The API server stores the object, and nothing happens. Install the controller and its CRDs first.
> - **Using a class name that does not exist.** A Gateway with an unknown `gatewayClassName` is never accepted.
> - **Using an experimental field with only the standard CRDs installed.** The API server rejects or drops it.
> - **Reading only the object you wrote.** The answer is in the `status` that the controller wrote.
