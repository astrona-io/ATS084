---
draft: true
exam_objectives:
- Customizing coreDNS for Services
---
# Pod DNS Policy And Tuning

The Corefile changes what CoreDNS answers for the whole cluster. The DNS settings of a Pod change what one workload asks for and where it asks. This part covers the four DNS policies, the `dnsConfig` field and the tuning of lookups and of CoreDNS itself.

## The DNS policy

The field `spec.dnsPolicy` of a Pod decides how the kubelet builds `/etc/resolv.conf`. The default is `ClusterFirst`.

| Policy | What the resolver file holds |
| --- | --- |
| `ClusterFirst` | The cluster DNS Service as the nameserver, with the cluster search list. Names outside the cluster domain are forwarded upstream by CoreDNS |
| `Default` | A copy of the resolver file of the node. The name is misleading, because it is not the default |
| `ClusterFirstWithHostNet` | The same as `ClusterFirst`, for a Pod that runs with `hostNetwork: true` |
| `None` | Nothing from the cluster. The Pod must set `dnsConfig` |

A Pod with `hostNetwork: true` and the policy `ClusterFirst` silently falls back to `Default`. A host-network Pod that must resolve Service names therefore needs `ClusterFirstWithHostNet`. A Pod with the policy `Default` cannot resolve Service names, because the node resolver does not know the cluster domain.

## The dnsConfig field

The field `spec.dnsConfig` adds to the resolver file or, with the policy `None`, builds it:

```yaml
spec:
  dnsPolicy: ClusterFirst
  dnsConfig:
    nameservers:
    - 192.0.2.53
    searches:
    - corp.example
    options:
    - name: ndots
      value: "2"
```

The kubelet merges these values with the generated ones. The nameserver is added to the list, the search entry is appended to the search list and an option with the same name replaces the generated option. A Pod may have at most three nameservers, and the search list is limited in length. With the policy `None`, at least one nameserver is required, or the Pod is rejected.

## Choosing ndots

The default `ndots:5` makes short Service names work, and it adds queries for external names. Lowering it has trade-offs:

- With `ndots:1`, any name that has a dot is looked up as written first. External names are fast, but `probe.starfleet` is looked up as an absolute name first and then falls back to the search list, so it still works after one failed query.
- With a value of 2, the name `probe.starfleet` still uses the search list first, and names with two or more dots go out directly.
- A name with fewer dots than the value always uses the search list first, so a Service short name keeps working in every case.

A workload that makes many external calls gains the most. Use a trailing dot in the application configuration when you control the name, because it avoids the search list without a change to the Pod.

## Reducing load

Every Pod that resolves names sends packets to the cluster IP of `kube-dns`. For a busy cluster, three measures are common.

More replicas: scale the CoreDNS Deployment, or use a proportional autoscaler that keeps a ratio of replicas to nodes. The default of two replicas is a minimum for availability, not a measure of capacity.

The `autopath` plugin: it lets CoreDNS answer the whole search list for a client with one query. It needs the Pod information of the `kubernetes` plugin, so it uses more memory and trusts the client address.

NodeLocal DNSCache: a DaemonSet runs a caching DNS agent on each node and listens on a link-local address, for example `169.254.20.10`. Pods ask the agent first. The agent answers from its cache and forwards misses to CoreDNS over TCP. This removes most cross-node DNS traffic and avoids connection tracking entries for UDP flows.

## Reading the settings of a Pod

```sh
kubectl -n starfleet get pod shuttle -o jsonpath='{.spec.dnsPolicy}{"\n"}'
kubectl -n starfleet exec shuttle -- cat /etc/resolv.conf
```

To see the effect of `dnsConfig`, create a Pod with `ndots` set to 2 and read its file:

```sh
kubectl -n starfleet apply -f - <<'YAML'
apiVersion: v1
kind: Pod
metadata:
  name: tuned
  namespace: starfleet
spec:
  dnsConfig:
    options:
    - name: ndots
      value: "2"
  containers:
  - name: client
    image: curlimages/curl:8.22.0
    command: ["sh", "-c", "while true; do sleep 30; done"]
YAML
kubectl -n starfleet wait --for=condition=Ready pod/tuned --timeout=120s
kubectl -n starfleet exec tuned -- cat /etc/resolv.conf
```

The last command shows `ndots:2` where `shuttle` shows `ndots:5`.

## Troubleshooting checklist

1. Read `/etc/resolv.conf` in the failing Pod. A wrong nameserver or search list explains most failures.
2. Check that the `kube-dns` Service has ready endpoints.
3. Check the CoreDNS logs for forwarding errors or reload errors.
4. Compare the answer for a full name with the answer for a short name.
5. Read the `dnsPolicy` of the Pod. A host-network Pod has special rules.

## Common pitfalls

> [!WARNING]
> `dnsPolicy: Default` does not mean the cluster default. It gives the Pod the resolver of the node, so Service names stop resolving.

- A `dnsConfig` change needs a new Pod, because the kubelet writes the file at start.
- The policy `None` without a nameserver is rejected.
- A host-network Pod needs `ClusterFirstWithHostNet` to resolve Service names.
- A low `ndots` value breaks nothing for Service short names, but a name that you expected to use the search list can go out as an absolute name first.
