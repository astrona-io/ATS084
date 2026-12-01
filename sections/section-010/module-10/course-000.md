# Service Types, Selectors And EndpointSlices

Pods are temporary. A pod gets a new IP address every time it is created, and a Deployment replaces pods during every rollout. A client cannot follow those addresses, so it needs something that stays the same.

A Service is the Kubernetes object that gives a set of pods one stable name and one stable address. The Service itself stores only the address, the ports and a selector. The EndpointSlice objects that the control plane builds from the selector hold the real pod addresses, and kube-proxy on each node turns both into packet rules.

## What you will learn

After this module, you can:

- name the Service types ClusterIP, NodePort, LoadBalancer and ExternalName, and say what a headless Service is;
- explain why a cluster IP is a virtual address and which component turns it into a pod address;
- say what `externalIPs` and `loadBalancerClass` do and who must provide the address or the load balancer;
- explain how a selector becomes EndpointSlices, and read them to find the pods that receive traffic;
- create a Service without a selector and attach an EndpointSlice that you manage yourself;
- explain what `publishNotReadyAddresses` changes for pods that are not ready.

## How the module is laid out

You start with **Service Types And The Virtual IP**, which describes what each type creates and what a cluster IP really is. A lab follows it, where you repair a Service and create one Service of each kind. **Selectors And EndpointSlices** then follows the path from a pod label to an endpoint, and it covers headless Services and EndpointSlices that you write by hand. The summary closes the module.

## Before you start

You should know the Kubernetes basics: pods, Deployments, labels and namespaces. A label is a key and value pair on an object, and a selector is a query that matches labels. You should also be able to use `kubectl get`, `kubectl describe`, `kubectl apply` and `kubectl exec`.

## Your playground

Your playground is a `kind` cluster with one control-plane node and one worker node. It runs Kubernetes v1.37.0 with the default network plugin and kube-proxy. The cluster already runs these workloads:

| Namespace | Object | What it is |
| --- | --- | --- |
| `starfleet` | `probe` Deployment, two pods, label `app: probe` | A small HTTP server (podinfo) on port 9898 |
| `starfleet` | `probe` Service | A ClusterIP Service on port 9898 that selects `app: probe` |
| `starfleet` | `shuttle` pod | A client pod with `curl` |
| `outpost` | `drifter` pod | A client pod with `curl`, in another namespace |

`kubectl` already points at the playground cluster. Start your playground now and keep it running while you read:

<!-- astrona:playground -->
