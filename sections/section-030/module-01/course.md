---
draft: true
exam_objectives:
- Customizing coreDNS for Services
---
# Cluster DNS Records And Resolution

Almost every Service call starts with a name. A client does not know the cluster IP of a Service, so it asks the DNS server of the cluster. This module explains which records Kubernetes publishes, what a Pod does with a short name, and how CoreDNS finds the answer.

Keep one sentence in mind: **a Pod resolves a name by trying each suffix in its search list, and CoreDNS answers from the API objects that it watches.**

The module has two parts. The first part lists the records for each kind of Service and for Pods. The second part follows one lookup from the application, through the resolver library of the Pod, to CoreDNS.

## Learning objectives

After this module you can:

- Write the full name of a Service, of a named port and of a Pod.
- Explain how the answer changes for ClusterIP, headless and ExternalName Services.
- Read `/etc/resolv.conf` in a Pod and explain every line.
- Explain why a name with fewer dots than `ndots` causes extra queries.
- Say which part of CoreDNS answers a cluster name and which part forwards other names.

## Before you start

You need to know what a Service and an EndpointSlice are. A DNS record is one answer that a DNS server returns for a name and a type. An `A` record holds an IPv4 address, a `CNAME` record holds another name, and an `SRV` record holds a host name and a port.

Your playground is a two-node kind cluster running Kubernetes 1.35 with the default network plugin and the default CoreDNS Deployment.

| Namespace | Object | What it is |
| --- | --- | --- |
| `starfleet` | Deployment `probe` (2 replicas) and Service `probe` | A small HTTP server (podinfo) on port 9898 |
| `starfleet` | Pod `shuttle` | A client Pod with `curl` |
| `outpost` | Pod `drifter` | A client Pod with `curl` in another namespace |

Launch the playground now and keep it running while you read the parts:

<!-- astrona:playground -->
