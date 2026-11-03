---
draft: true
exam_objectives:
- Customizing coreDNS for Services
---
# Summary

Kubernetes builds DNS answers from API objects. A ClusterIP Service resolves to its cluster IP, a headless Service resolves to the addresses of its ready Pods, and an ExternalName Service resolves to a `CNAME` for another name. Named ports add `SRV` records, and Pod addresses have a name that encodes the address with dashes.

## What you learned

The kubelet writes `/etc/resolv.conf` into each Pod with the cluster IP of the `kube-dns` Service, a search list that starts with the namespace of the Pod, and `ndots:5`. The resolver library of the container expands a name that has fewer than five dots with each suffix of the search list, so a short name finds a Service in the same namespace and a name with a namespace finds a Service in another one. External names cost extra queries unless they end in a dot.

CoreDNS answers cluster names with the `kubernetes` plugin from a cache that it fills with a watch, and it forwards every other name to the resolver of the node.

- A short name works only in the namespace of the Service.
- A headless Service leaves the choice of Pod to the client.
- An ExternalName Service is an alias in DNS only.
- A change of the Corefile does not change the resolver file of an existing Pod.

<!-- astrona:playground:destroy -->
