---
draft: true
exam_objectives:
- Understanding kube-proxy and CNI Alternatives
---
# CNI Plugins And kube-proxy Replacement

kube-proxy is one way to implement Services, and it is not the only way. A network plugin that runs its own kernel datapath can serve Services itself, and then kube-proxy has nothing to do. This module explains what a CNI plugin is responsible for, how common plugins differ, and how an eBPF plugin replaces kube-proxy.

Keep one sentence in mind: **the Kubernetes network model fixes the result, so every Service must work, but each cluster chooses the component that does the work.**

The module has two parts. The first part describes the plugin contract and compares common plugins. The second part explains kube-proxy replacement with Cilium and how to verify it.

## Learning objectives

After this module you can:

- State what a CNI plugin does when a Pod starts and when it stops.
- Compare Flannel, Calico, Cilium and kindnet by the way they connect Pods, route traffic and enforce policy.
- Explain how socket-level and packet-level eBPF programs implement a Service without iptables rules.
- Install a cluster without kube-proxy and check that Services still work.

## Before you start

You need the kube-proxy basics: it watches Services and EndpointSlices and writes node rules. eBPF is a Linux kernel feature that runs small verified programs at hooks inside the kernel.

Your playground is a two-node kind cluster running Kubernetes 1.35 with no default network plugin and no kube-proxy. The playground installs Cilium 1.20.2 with kube-proxy replacement turned on.

| Namespace | Object | What it is |
| --- | --- | --- |
| `starfleet` | Deployment `probe` (2 replicas) and Service `probe` | A small HTTP server on port 9898 |
| `starfleet` | Pod `shuttle` | A client Pod with `curl` |
| `outpost` | Pod `drifter` | A client Pod with `curl` in another namespace |

Launch the playground now and keep it running while you read the parts:

<!-- astrona:playground -->
