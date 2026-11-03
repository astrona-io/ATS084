---
draft: true
exam_objectives:
- Customizing coreDNS for Services
---
# Customizing The Corefile And Pod DNS

The default DNS setup fits most clusters, and some clusters need more. A team may want to send one zone to its own DNS server, rename a legacy host, lower the cost of external lookups or give one Pod a different resolver. This module shows where each of those changes is made and how to check it.

Keep one sentence in mind: **the cluster-wide behavior lives in the Corefile of CoreDNS, and the behavior of one Pod lives in its DNS policy and `dnsConfig`.**

The module has two parts. The first part reads the Corefile and shows how to change it. The second part covers the DNS settings of a single Pod and the tuning of `ndots` and replicas.

## Learning objectives

After this module you can:

- Name the job of each plugin in the default Corefile.
- Add a rewrite rule and a stub zone, and explain how CoreDNS reloads the change.
- Choose between the four DNS policies of a Pod.
- Set `dnsConfig` fields and lower `ndots` for one workload.
- Explain what NodeLocal DNSCache and more CoreDNS replicas change.

## Before you start

You need to know the lookup path of a Pod: the resolver file of the Pod, the search list and the `kube-dns` Service. A ConfigMap is an API object that holds configuration text, and CoreDNS reads its configuration from a ConfigMap that is mounted as a file.

Your playground is a two-node kind cluster running Kubernetes 1.35 with the default network plugin and the default CoreDNS Deployment.

| Namespace | Object | What it is |
| --- | --- | --- |
| `starfleet` | Deployment `probe` (2 replicas) and Service `probe` | A small HTTP server (podinfo) on port 9898 |
| `starfleet` | Pod `shuttle` | A client Pod with `curl` |
| `outpost` | Pod `drifter` | A client Pod with `curl` in another namespace |

Launch the playground now and keep it running while you read the parts:

<!-- astrona:playground -->
