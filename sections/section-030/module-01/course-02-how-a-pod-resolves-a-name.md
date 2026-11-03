---
draft: true
exam_objectives:
- Customizing coreDNS for Services
---
# How A Pod Resolves A Name

A lookup passes through three places: the resolver library inside the container, the DNS Service of the cluster and the CoreDNS Pods behind it. Each place has its own rules, and most DNS problems in a cluster come from a misunderstanding of one of them. This part follows one lookup from start to finish.

## The file the kubelet writes

When the kubelet starts a Pod with the default DNS policy, it writes `/etc/resolv.conf` into the container. The file has three kinds of lines:

```
search starfleet.svc.cluster.local svc.cluster.local cluster.local
nameserver 10.96.0.10
options ndots:5
```

The `nameserver` line holds the cluster IP of the Service `kube-dns` in the namespace `kube-system`. The name of that Service stays `kube-dns` for historic reasons, although the Pods behind it run CoreDNS. The `search` line holds three suffixes that depend on the namespace of the Pod. The `options` line sets `ndots:5`.

The exact values on your cluster can differ. The first search entry always uses the namespace of the Pod, and the nameserver is the cluster IP of the `kube-dns` Service.

## The search list and ndots

The resolver library of the container (glibc or musl) decides which names to ask for. The rule is:

1. If the name ends in a dot, it is absolute. The library asks for exactly that name.
2. If the name has fewer dots than `ndots`, the library appends each search suffix in order and asks for each result. It asks for the name as written last.
3. If the name has `ndots` dots or more, the library asks for the name as written first and tries the suffixes only if that fails.

The name `probe` has no dot, so the library asks for `probe.starfleet.svc.cluster.local` first. That name exists, so the lookup ends there. The name `probe.starfleet` has one dot, and the library asks for `probe.starfleet.starfleet.svc.cluster.local` first. That name does not exist, so the answer is `NXDOMAIN` (the name does not exist), and the second suffix `probe.starfleet.svc.cluster.local` returns an answer.

A name of an external site such as `example.org` has one dot. With `ndots:5` the library first asks for `example.org.starfleet.svc.cluster.local`, `example.org.svc.cluster.local` and `example.org.cluster.local`, and each query returns `NXDOMAIN`. Only the fourth query asks for the real name. Each external lookup therefore costs up to four times as many queries as needed, and a lookup that asks for both `A` and `AAAA` doubles that number again.

A trailing dot avoids the search list. A call to `example.org.` goes straight to the real name.

## What CoreDNS does with a query

The Service `kube-dns` has the cluster IP that the kubelet writes into the Pods. Its endpoints are the CoreDNS Pods, so the DNS packets are balanced by the normal Service rules. Both UDP and TCP port 53 are published.

CoreDNS is a chain of plugins. Each plugin looks at the query and either answers, changes it or passes it on. For a name that ends in the cluster domain, the `kubernetes` plugin answers. It does not store zone files. It keeps a local cache of Services, EndpointSlices, Pods and Namespaces that it fills with a watch on the API server, and it builds the answer from that cache.

For any other name, the `forward` plugin sends the query to an upstream resolver. In the default Corefile the upstream is the `/etc/resolv.conf` of the node, so a cluster uses the DNS servers of its host. The `cache` plugin keeps answers for a short time, and the `loop` plugin stops CoreDNS if it detects that the upstream is itself.

## A complete example

For `curl http://probe.starfleet:9898` from `drifter` in the namespace `outpost`, the steps are:

1. The library reads `/etc/resolv.conf`. The name has one dot, which is fewer than five.
2. The library asks `10.96.0.10` for `probe.starfleet.outpost.svc.cluster.local`. CoreDNS returns `NXDOMAIN`.
3. The library asks for `probe.starfleet.svc.cluster.local`. CoreDNS returns the cluster IP of the Service.
4. `curl` connects to the cluster IP, and the node rules choose a Pod.

Steps 2 and 3 happen for both `A` and `AAAA`, and some libraries send them in parallel.

## Reading the file and the queries

Use these commands in the playground to look at the real values:

```sh
kubectl -n starfleet exec shuttle -- cat /etc/resolv.conf
kubectl -n outpost exec drifter -- cat /etc/resolv.conf
kubectl -n kube-system get service kube-dns
kubectl -n kube-system get endpointslices -l kubernetes.io/service-name=kube-dns
```

Compare the first search entry of the two Pods. Then compare the nameserver line with the cluster IP of `kube-dns`. To see the CoreDNS side, read the logs of one CoreDNS Pod:

```sh
kubectl -n kube-system logs deployment/coredns --tail=20
```

The default Corefile has the `errors` plugin but not the `log` plugin, so the logs show errors and not each query.

## Failures and what they mean

| Symptom | Likely cause |
| --- | --- |
| `NXDOMAIN` for a short name | The client is in a different namespace than the Service |
| A long delay on external names | Search suffixes and a high `ndots` cause extra queries, or the upstream is slow |
| `SERVFAIL` for every name | CoreDNS cannot reach the API server or the upstream |
| Timeout for every name | The `kube-dns` Service has no ready endpoints, or port 53 is blocked |
| Name resolves on a node but not in a Pod | The Pod uses another DNS policy |

## Common pitfalls

> [!WARNING]
> The resolver does not stop at the first `NXDOMAIN` for a name with fewer dots than `ndots`. It tries the next suffix, and this is the normal path, not an error.

- The Service is called `kube-dns`, and the Pods run CoreDNS.
- A change of the Corefile does not change `/etc/resolv.conf` in existing Pods.
- Libraries differ: some applications ignore `ndots` or cache answers for the life of the process.
- A DNS answer is cached by the client and by CoreDNS, so a changed Service can resolve to the old value for a short time.
