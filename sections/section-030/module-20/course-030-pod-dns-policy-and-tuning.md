# Pod DNS Policy And Tuning

The Corefile changes what CoreDNS answers for every pod in the cluster. Often you want a smaller change: one workload that makes many external calls and wastes queries on the search list, a pod on the host network that must still resolve Services, or a pod that must use a special resolver. Kubernetes gives each pod two fields for this, `dnsPolicy` and `dnsConfig`. The kubelet reads them when it starts the pod and writes `/etc/resolv.conf` from them.

## The DNS policy

Start with the policy of a pod that already runs:

```sh
kubectl -n starfleet get pod shuttle -o jsonpath='{.spec.dnsPolicy}{"\n"}'
```

The command prints `ClusterFirst`, the value that Kubernetes sets when a pod does not name one. The field `spec.dnsPolicy` accepts four values, and each one tells the kubelet where the resolver file comes from:

| Policy | What the kubelet writes into `/etc/resolv.conf` |
| --- | --- |
| `ClusterFirst` | The cluster IP of `kube-dns` as nameserver, the cluster search list and `ndots:5`. CoreDNS forwards names outside the cluster domain upstream |
| `ClusterFirstWithHostNet` | The same as `ClusterFirst`, for a pod with `hostNetwork: true` |
| `Default` | The resolver settings of the node that runs the pod |
| `None` | Nothing from the cluster or the node; everything comes from `dnsConfig` |

![Diagram: where each DNS policy takes the nameserver and search list from](images/dns-policy-sources.svg)

`ClusterFirst` and `ClusterFirstWithHostNet` point the pod at CoreDNS, `None` at the servers that `dnsConfig` lists, and only `Default` at the resolver of the node.

Two of these values cause most surprises. The name `Default` is misleading: it is not the default policy. A pod with `dnsPolicy: Default` uses the resolver of the node, which does not know the cluster domain, so Service names stop resolving in that pod. The second surprise involves the host network. A pod with `hostNetwork: true` shares the network of the node. If such a pod keeps the policy `ClusterFirst`, the kubelet quietly falls back to the behavior of `Default`. A host-network pod that must resolve Service names therefore needs `dnsPolicy: ClusterFirstWithHostNet`.

## The dnsConfig field

The field `spec.dnsConfig` adds settings to the generated resolver file, or, with the policy `None`, provides all of them. It has three lists:

- `nameservers`: up to three IP addresses of DNS servers. With the policy `None`, at least one is required.
- `searches`: extra search domains. Together with the generated ones, the list may hold at most 32 domains and 2048 characters.
- `options`: resolver options, each with a `name` and an optional `value`, such as `ndots`.

With a policy other than `None`, the kubelet merges these lists into the generated file. Extra nameservers and search domains are added to the generated ones, duplicates are removed, and an option replaces a generated option of the same name. A pod with the policy `None` gets exactly what `dnsConfig` lists. To keep Service names working under `None`, you must list the cluster IP of `kube-dns` as a nameserver and the search domains yourself.

## Lowering ndots for one pod

The default `ndots:5` makes short Service names work, and it costs extra queries for every external name with fewer than five dots. A pod that calls many external services gains the most from a lower value. Save this as `pod-tuned.yaml`:

```yaml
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
```

Apply it, wait for the pod, and read its resolver file:

```sh
kubectl apply -f pod-tuned.yaml
kubectl -n starfleet wait --for=condition=Ready pod/tuned --timeout=120s
kubectl -n starfleet exec tuned -- cat /etc/resolv.conf
```

The `options` line shows `ndots:2`, where `shuttle` shows `ndots:5`; the nameserver and search lines are the same as in `shuttle`, because the policy is still `ClusterFirst`. Now a name with two or more dots, such as `api.example.org`, is asked for as written first. A short name such as `probe` has no dot, fewer than two, so it still goes through the search list first and still works.

Choose the value with care. With `ndots:1`, the name `probe.starfleet` has one dot, so the resolver asks for it as written first, gets `NXDOMAIN`, and only then tries the search list. It still resolves, at the cost of one failed query. When you control the configuration of an application, a trailing dot on external names, as in `api.example.org.`, avoids the search list without any change to the pod.

The kubelet writes the resolver file once, when the pod starts. A changed `dnsPolicy` or `dnsConfig` therefore needs a new pod; for a Deployment, a change of the pod template starts new pods for you.

## Reducing the load on cluster DNS

Every lookup of every pod goes to the cluster IP of `kube-dns`. On a busy cluster, three measures reduce the load.

The first is more CoreDNS replicas. The default of two replicas is a minimum for availability, not a measure of capacity. You can scale the Deployment, or run a proportional autoscaler that keeps a ratio of replicas to nodes or cores.

The second is the `autopath` plugin of CoreDNS. It answers the whole search list for a client in one round trip: when the first suffixed query arrives, CoreDNS tries the remaining suffixes itself and returns the first answer that exists. It needs the `kubernetes` plugin to track pods (`pods verified`), which costs memory on the CoreDNS pods.

The third is NodeLocal DNSCache. A DaemonSet runs a caching DNS agent on each node, listening on a link-local address such as `169.254.20.10`. Pods ask the agent on their own node, the agent answers from its cache, and it sends misses to CoreDNS over TCP. This removes most DNS traffic between nodes and avoids connection tracking entries for short UDP flows, which are a common cause of lost DNS packets.

## A troubleshooting order

When a pod cannot resolve a name, check the places in the order a query passes them:

1. Read `/etc/resolv.conf` in the failing pod. A wrong nameserver or search list explains most failures.
2. Read the `dnsPolicy` of the pod, especially for a pod with `hostNetwork: true`.
3. Check that the `kube-dns` Service has ready endpoints.
4. Compare the answer for the full name with the answer for the short name.
5. Read the CoreDNS logs for reload errors or upstream errors.

You can now change DNS for one pod without touching the rest of the cluster, and you know when a policy breaks Service names. Together with the Corefile, that covers both sides of DNS in a cluster: what CoreDNS answers, and what each pod asks.

## Common pitfalls

> [!WARNING]
> `dnsPolicy: Default` is not the cluster default; it gives the pod the resolver of the node, and Service names stop resolving. A host-network pod needs `ClusterFirstWithHostNet`. The policy `None` needs at least one nameserver in `dnsConfig`, and without the `kube-dns` address and the search list it cannot resolve Service names. A change of `dnsPolicy` or `dnsConfig` needs a new pod.
