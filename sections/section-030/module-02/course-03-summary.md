---
draft: true
exam_objectives:
- Customizing coreDNS for Services
---
# Summary

Cluster-wide DNS behavior lives in the Corefile, which is the key `Corefile` of the ConfigMap `coredns` in `kube-system`. The behavior of one workload lives in the `dnsPolicy` and `dnsConfig` fields of its Pod.

## What you learned

The Corefile is a list of server blocks with plugins. The `kubernetes` plugin answers cluster names, `forward` sends other names upstream, `cache` and `loop` protect the service and `reload` applies a changed file without a restart after about a minute or two. A `rewrite` rule answers one name with the record of another, and an extra server block sends one zone to its own DNS server.

A Pod uses `ClusterFirst` by default. `Default` copies the resolver file of the node and cannot resolve Service names. A host-network Pod needs `ClusterFirstWithHostNet`, and `None` builds the file only from `dnsConfig`. A lower `ndots` reduces extra queries for external names. More CoreDNS replicas, `autopath` and NodeLocal DNSCache reduce the load on the cluster DNS.

- Do not remove the `kubernetes`, `health` or `ready` plugins.
- A change of the Corefile is not instant.
- A `dnsConfig` change needs a new Pod.
- `dnsPolicy: Default` is not the cluster default.

<!-- astrona:playground:destroy -->
