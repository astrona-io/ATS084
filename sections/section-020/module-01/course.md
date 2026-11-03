---
draft: true
exam_objectives:
- Understanding kube-proxy and CNI Alternatives
---
# How kube-proxy Implements Services

A Service address is virtual. Something on every node must notice each Service and each endpoint, and must turn the virtual address into a Pod address. On most clusters that component is kube-proxy. This module explains what it watches, which rules it writes in each mode, and how to read them.

Keep one sentence in mind: **kube-proxy does not carry packets. It programs the kernel of each node, and the kernel rewrites and forwards the packets.**

The module has two parts. The first part describes the three modes and the rule structure each one builds. The second part shows how to read the active mode, the rules of one Service and the connection tracking table.

## Learning objectives

After this module you can:

- Explain what kube-proxy watches and what it writes on each node.
- Compare the iptables, IPVS and nftables modes.
- Describe the chain structure of the iptables and nftables modes.
- Read the active mode of kube-proxy from its configuration.
- Explain how connection tracking keeps established connections working when rules change.

## Before you start

You need the Service basics: a Service has a cluster IP and a selector, and EndpointSlices list the Pod addresses.

Your playground is a two-node kind cluster running Kubernetes 1.35. The cluster runs kube-proxy in nftables mode with the default network plugin. Netfilter is the packet filtering framework of the Linux kernel, and nftables is its newer rule interface.

| Namespace | Object | What it is |
| --- | --- | --- |
| `starfleet` | Deployment `probe` (2 replicas) and Service `probe` | A small HTTP server on port 9898 |
| `starfleet` | Pod `shuttle` | A client Pod with `curl` |
| `outpost` | Pod `drifter` | A client Pod with `curl` in another namespace |

Launch the playground now and keep it running while you read the parts:

<!-- astrona:playground -->
