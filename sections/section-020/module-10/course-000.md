# How kube-proxy Implements Services

A Service address is virtual. No pod and no network interface owns the cluster IP of a Service, yet a request to it reaches a pod. Something on every node must notice each Service and each endpoint, and must turn the virtual address into a pod address. On most clusters that component is kube-proxy.

kube-proxy does not carry packets. It runs on every node, watches the API server, and programs the kernel of its node. The kernel then rewrites and forwards each packet by itself. This module explains what kube-proxy watches, which rules it writes in each of its modes, and how you read those rules when a Service does not answer.

## What you will learn

After this module, you can:

- explain what kube-proxy watches and what it writes on each node;
- compare the iptables, IP Virtual Server (IPVS) and nftables modes, including the deprecation of IPVS and the differences you meet when you move to nftables;
- read which mode a cluster asks for and which mode actually runs, and change the mode;
- follow one Service from its cluster IP and EndpointSlice into the node rules;
- explain how connection tracking keeps an established connection on its pod when the rules change.

## How the module is laid out

**The kube-proxy Modes** describes what kube-proxy reads and the rule structure that each mode builds in the kernel. **Reading kube-proxy State** then shows where the mode is set, how to follow one Service through the rules, and how the connection tracking table and the health and metrics ports help you find a fault. A lab follows it, in which you move a cluster from iptables to nftables mode and prove that the new rules serve a node port.

## Before you start

You should know the Service basics: a Service has a cluster IP and a selector, and its EndpointSlices list the addresses of the ready pods it selects. You should be able to use `kubectl get`, `kubectl apply` and `kubectl exec`.

## Your playground

Your playground is a `kind` cluster with one control-plane node and one worker. It runs Kubernetes v1.35 with the default kind network plugin and kube-proxy in nftables mode. Netfilter is the packet filtering framework of the Linux kernel, and nftables is its newer rule interface. The cluster already runs these workloads:

| Namespace | Object | What it is |
| --- | --- | --- |
| `starfleet` | `probe` Deployment, two pods, label `app: probe` | A small web server (podinfo) that listens on port 9898 |
| `starfleet` | `probe` Service | Port 9898, forwards to port 9898 of the `probe` pods |
| `starfleet` | `shuttle` pod | A client pod with `curl` |
| `outpost` | `drifter` pod | A client pod with `curl`, in another namespace |

Start your playground now and keep it running while you read:

<!-- astrona:playground -->
