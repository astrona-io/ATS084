# Summary

Cluster-wide DNS behavior lives in the Corefile, the key `Corefile` of the ConfigMap `coredns` in `kube-system`. A Corefile is a list of server blocks, and a query goes to the block with the longest matching zone. Inside a block, plugins run in an order fixed when CoreDNS was built, not in the order of the lines. The `kubernetes` plugin answers cluster names, `forward` sends other names upstream, `cache` keeps answers, `loop` stops forwarding loops, `health` and `ready` keep the pods alive, and `reload` loads a changed file without a restart.

A change reaches CoreDNS in one to two minutes: the kubelet updates the mounted file, then `reload` loads it. A broken file is logged and ignored, so the logs are the only proof that a change worked. A safe edit saves a copy of the Corefile first, adds lines instead of retyping the file, reads the logs, and restores the copy if needed.

Three additions cover most needs. A `rewrite` rule with `name exact` answers one name with the record of another. A stub zone is an extra server block with its own `forward` line for one domain. The `hosts` plugin answers fixed names from hosts-file lines, and without `fallthrough` it stops every other name from resolving.

The DNS of one pod lives in `dnsPolicy` and `dnsConfig`. `ClusterFirst` is the default. `Default` uses the resolver of the node and cannot resolve Service names, a host-network pod needs `ClusterFirstWithHostNet`, and `None` builds the resolver file only from `dnsConfig`. A lower `ndots` saves queries for external names. More CoreDNS replicas, `autopath` and NodeLocal DNSCache reduce the load on cluster DNS.

- Keep `kubernetes`, `ready` and `health` in the Corefile.
- A Corefile change is not instant; read the logs.
- A `hosts` block needs `fallthrough`.
- A `dnsPolicy` or `dnsConfig` change needs a new pod.

<!-- astrona:playground:destroy -->
