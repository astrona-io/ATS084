# ClusterIP Allocation And Dual-Stack Services

Every Service of type `ClusterIP`, `NodePort` or `LoadBalancer` gets a cluster IP: a virtual address that stays the same for the whole life of the Service. Some component must pick that address, make sure no other Service has it, and know which ranges it may use. In a cluster that runs both IPv4 and IPv6, it may also have to pick two addresses for one Service.

The Kubernetes API server (`kube-apiserver`) does this work. It takes addresses from the Service ranges of the cluster, which it stores as ServiceCIDR objects, and it records every address it hands out as an IPAddress object. The Service fields `clusterIP`, `clusterIPs`, `ipFamilies` and `ipFamilyPolicy` tell it what to allocate for one Service.

## What you will learn

After this module, you can:

- explain how the API server splits a Service range into a static band and a dynamic band, and choose a safe fixed `clusterIP`;
- read the ServiceCIDR and IPAddress objects, and add a ServiceCIDR to give the cluster more Service addresses;
- explain why a ServiceCIDR that is still in use cannot be deleted;
- create Services with `SingleStack`, `PreferDualStack` and `RequireDualStack`, and choose the order of `ipFamilies`;
- change an existing Service from single-stack to dual-stack and back, and say what Kubernetes keeps.

## How the module is laid out

You start with **ClusterIP Allocation**, which follows one address from the Service range to the Service and shows how fixed addresses, conflicts and extra ranges work. **Dual-Stack Services** then gives one Service an IPv4 and an IPv6 address, and shows how the address families appear in the Service and its EndpointSlices. A graded lab follows the last part, and the summary closes the module.

## Before you start

You should know what a Service, a selector and an EndpointSlice are, and how to use `kubectl get`, `kubectl apply` and `kubectl exec`. You should also be able to read an IPv4 address range in CIDR notation, such as `10.96.0.0/16`, which means "every address that starts with the first 16 bits of `10.96.0.0`".

## Your playground

Your playground is a dual-stack `kind` cluster that runs Kubernetes v1.37.0 with one control-plane node and one worker node. Every node and every pod has an IPv4 and an IPv6 address. The cluster already runs these workloads:

| Namespace | Object | What it is |
| --- | --- | --- |
| `starfleet` | `probe` Deployment, two pods, label `app: probe` | A small web server (podinfo) on port 9898 |
| `starfleet` | `probe` Service | Port 9898, no `ipFamilyPolicy` set, so it has one IPv4 cluster IP |
| `starfleet` | `shuttle` pod, label `app: shuttle` | A client pod with `curl` |

`kubectl` already points at the playground cluster. Start your playground now and keep it running while you read:

<!-- astrona:playground -->
