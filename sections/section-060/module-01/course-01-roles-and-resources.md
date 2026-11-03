---
draft: true
exam_objectives:
- Managing Traffic with the Gateway API (Gateway, HTTPRoutes)
---
# Roles And Resources Of The Gateway API

The Gateway API is a set of resource types that describe how traffic enters a cluster. It exists because one object that mixes infrastructure settings and application routing is hard to share between teams. The Gateway API splits the work into resources that different people own.

## Why the API is split

The older Ingress object holds a hostname, a path and a Service in one place, and anything beyond that goes into controller-specific annotations. Two problems follow. A team that owns an application must edit an object that also decides how the load balancer is configured. And every controller uses different annotations, so the object is not portable.

The Gateway API addresses both problems with three layers:

1. The infrastructure provider defines a GatewayClass, which names a kind of load balancer and the controller that runs it.
2. The cluster operator creates a Gateway from a class. The Gateway declares listeners, which are the ports and protocols that accept traffic.
3. The application developer creates routes, such as an HTTPRoute, which say how requests that arrive at a listener are matched and where they go.

Each layer is a separate object with its own permissions. A developer can be allowed to create routes in one namespace without being allowed to change listeners or classes.

## The resources

| Resource | Scope | Owner | What it declares |
| --- | --- | --- | --- |
| GatewayClass | Cluster | Infrastructure provider | Which controller handles Gateways of this class |
| Gateway | Namespace | Cluster operator | Listeners: port, protocol, optional hostname and TLS settings |
| HTTPRoute | Namespace | Application developer | Rules that match HTTP requests and choose backends |
| GRPCRoute, TLSRoute, TCPRoute, UDPRoute | Namespace | Application developer | The same idea for other protocols |
| ReferenceGrant | Namespace | Owner of the target | Permission for an object in another namespace to refer to a target here |

The Gateway API is not part of the core Kubernetes release. Its resource definitions are installed as CRDs, and they have their own version, for example `v1`. The CRDs alone do nothing. A controller must be installed that watches the objects and configures a data plane, which is the software that carries the traffic.

## The GatewayClass

A GatewayClass is small. Its main field is `spec.controllerName`, a string that a controller recognizes as its own:

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: GatewayClass
metadata:
  name: eg
spec:
  controllerName: gateway.envoyproxy.io/gatewayclass-controller
```

The controller of Envoy Gateway watches all GatewayClass objects, picks those with its own `controllerName`, and sets the condition `Accepted` on them. A class that no controller claims stays without that condition, and Gateways that use it do not become ready.

A class can also carry `spec.parametersRef`, which points to a controller-specific object with settings for the data plane. For Envoy Gateway the object is an EnvoyProxy resource. This is the place for options such as the type of the proxy Service.

## The Gateway

A Gateway selects a class with `spec.gatewayClassName` and lists listeners:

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

When the controller accepts the Gateway, it creates the data plane. For Envoy Gateway this is an Envoy proxy Deployment and a Service in the namespace `envoy-gateway-system`. The Service type is `LoadBalancer` unless the class parameters say otherwise. On a cluster without a cloud load balancer, that type leaves the external address empty, which is why a local playground uses `ClusterIP`.

## Roles in practice

The split is useful only when permissions follow it. A typical setup grants these rights with RBAC:

- The infrastructure provider can create and change GatewayClass objects.
- The cluster operator can create and change Gateways in a shared namespace.
- A developer can create routes in the namespace of the application and cannot change a Gateway.

The Gateway then decides which routes may attach through `allowedRoutes` on each listener. This is how a shared Gateway stays under the control of the operator while many teams add routes.

## Standard and experimental channels

The project ships its CRDs in two channels. The standard channel holds the resources and fields that are stable, such as GatewayClass, Gateway and HTTPRoute. The experimental channel adds resources and fields that may still change, such as some of the non-HTTP routes. A cluster has one set of CRDs at a time, and a field that exists only in the experimental channel is rejected or dropped when only the standard CRDs are installed.

The Envoy Gateway Helm chart that this course installs includes the Gateway API CRDs. The bundled definitions come from the experimental channel in the pinned chart version.

## Conditions show the result

Every Gateway API object has a `status` with conditions. A condition has a `type`, a `status` of `True` or `False`, a `reason` and a `message`. The controller writes them, and they are the first place to look when something does not work.

| Object | Condition | Meaning when True |
| --- | --- | --- |
| GatewayClass | `Accepted` | A controller claimed the class and accepts its settings |
| Gateway | `Accepted` | The controller accepts the Gateway |
| Gateway | `Programmed` | The data plane is configured and has an address |
| HTTPRoute | `Accepted` | The route attached to a parent Gateway listener |
| HTTPRoute | `ResolvedRefs` | Every backend reference points to a usable target |

## Try it

In the playground, read the class and the Gateway:

```sh
kubectl get gatewayclass eg -o jsonpath='{.spec.controllerName}{"\n"}'
kubectl -n starfleet get gateway edge -o jsonpath='{range .status.conditions[*]}{.type}={.status}{"\n"}{end}'
kubectl -n envoy-gateway-system get deployments,services
```

The first command prints the controller name of the class. The second prints each condition of the Gateway. The third lists the controller and the proxy that it created for the Gateway.

## Common mistakes

- Installing a Gateway without a controller. The object is stored and nothing happens.
- Setting a `gatewayClassName` that does not exist. The Gateway never gets accepted.
- Using a field from the experimental channel with only the standard CRDs installed.
- Reading only the object that you wrote. The answer is in the `status` that the controller wrote.
