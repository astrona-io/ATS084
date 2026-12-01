# Ports, Traffic Policies And Session Affinity

A Service address is only half of the contract. The Service must also say which port the client uses, which port the pod listens on, and which protocol the connection speaks. Most Service faults are port faults: the Service has endpoints, and every connection still fails.

Once the ports are right, you can change which endpoint takes a connection. A Service can send it to any pod, only to a pod on the same node, to a pod close to the client, or always to the same pod for one client. These fields never change the Service address; they only choose among the endpoints that already exist.

## What you will learn

After this module, you can:

- explain `port`, `targetPort` and `nodePort`, and write a Service with named ports and more than one port;
- choose the protocol for TCP, UDP and SCTP traffic and say what `appProtocol` does;
- explain what `externalTrafficPolicy: Local` does to load balancing and to the client source address;
- explain `internalTrafficPolicy` and configure client IP session affinity;
- use `trafficDistribution` with `PreferSameZone` and `PreferSameNode`, and read the hints in an EndpointSlice;
- explain Topology Aware Routing with the `service.kubernetes.io/topology-mode` annotation and its safeguards.

## How the module is laid out

You start with **Ports And Protocols**, which maps every port field of a Service. **Traffic Policies And Session Affinity** then explains the fields that restrict endpoints to the local node or keep a client on one pod, and a lab follows it. **Topology Aware Routing** closes the teaching with the fields that prefer nearby endpoints across zones and nodes, followed by its own lab. The summary closes the module.

## Before you start

You should know the Service basics: a Service selects pods with a label selector, and EndpointSlice objects list the pod addresses. You should also be able to use `kubectl get`, `kubectl apply`, `kubectl patch` and `kubectl exec`.

## Your playground

Your playground is a `kind` cluster with one control-plane node and one worker node. It runs Kubernetes v1.37.0 with the default network plugin and kube-proxy. The control-plane node has the label `topology.kubernetes.io/zone=zone-a`, and the worker node has `topology.kubernetes.io/zone=zone-b`. The cluster already runs these workloads:

| Namespace | Object | What it is |
| --- | --- | --- |
| `starfleet` | `probe` Deployment, two pods, label `app: probe` | podinfo with the container ports `http` (9898) and `metrics` (9797) |
| `starfleet` | `probe` Service | A ClusterIP Service on port 9898 that selects `app: probe` |
| `starfleet` | `shuttle` pod | A client pod with `curl` |
| `outpost` | `drifter` pod | A client pod with `curl`, in another namespace |

`kubectl` already points at the playground cluster. Start your playground now and keep it running while you read:

<!-- astrona:playground -->
