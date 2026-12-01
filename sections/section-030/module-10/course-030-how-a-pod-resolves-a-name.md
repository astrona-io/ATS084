# How A Pod Resolves A Name

A name lookup passes through three places: the resolver library inside the container, the `kube-dns` Service of the cluster, and the CoreDNS pods behind that Service. Each place follows its own rules. When a short name works in one namespace and fails in another, or when external names are slow, the cause is almost always one of these rules. This part follows one lookup from the application to CoreDNS and back.

## The file the kubelet writes

When the kubelet starts a pod with the default DNS policy, it writes the resolver file `/etc/resolv.conf` into the container. Read it in two pods from different namespaces:

```sh
kubectl -n starfleet exec shuttle -- cat /etc/resolv.conf
kubectl -n outpost exec drifter -- cat /etc/resolv.conf
```

On a cluster with the default cluster domain, the file of `shuttle` has this shape; the nameserver address on your cluster can differ:

```
search starfleet.svc.cluster.local svc.cluster.local cluster.local
nameserver 10.96.0.10
options ndots:5
```

The file has three kinds of lines. The `nameserver` line holds the cluster IP of the Service `kube-dns` in `kube-system`. The Service keeps the name `kube-dns` for historical reasons, but the pods behind it run CoreDNS. The `search` line holds the search list, the suffixes that the resolver adds to short names. Its first entry contains the namespace of the pod, so in `drifter` it reads `outpost.svc.cluster.local`. The `options` line sets `ndots:5`, which decides when the search list is used.

Compare the nameserver with the Service and its endpoints:

```sh
kubectl -n kube-system get service kube-dns
kubectl -n kube-system get endpointslices -l kubernetes.io/service-name=kube-dns
```

The nameserver address equals the cluster IP of `kube-dns`, and the EndpointSlice lists the CoreDNS pods on port 53 for both UDP and TCP. DNS packets therefore follow the normal Service rules of the node to one of the CoreDNS pods.

## The search list and ndots

The resolver library of the container, usually glibc or musl, decides which names it asks for. It counts the dots in the name and compares the count with `ndots`:

1. A name that ends in a dot is absolute. The library asks for exactly that name and never uses the search list.
2. A name with fewer dots than `ndots` gets each search suffix appended in turn, and the library asks for each result until one exists. It asks for the name as written last.
3. A name with `ndots` dots or more is asked for as written first. The library tries the suffixes only if that fails.

Take the call `curl http://probe.starfleet:9898` from `drifter` in `outpost`:

1. The library reads `/etc/resolv.conf`. The name has one dot, fewer than five, so the search list comes first.
2. It asks for `probe.starfleet.outpost.svc.cluster.local`. CoreDNS answers `NXDOMAIN`, the DNS code for a name that does not exist.
3. It asks for `probe.starfleet.svc.cluster.local`. CoreDNS returns the cluster IP of `probe`.
4. `curl` connects to the cluster IP, and the node rules pick a `probe` pod.

![Diagram: the queries the resolver of drifter sends for probe.starfleet](images/search-list-lookup.svg)

The first suffix produces a name that does not exist, and the second suffix produces the name of the Service.

Run the same call yourself; it prints `200`, and the failed first query stays invisible to the application:

```sh
kubectl -n outpost exec drifter -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe.starfleet:9898/healthz
```

The `NXDOMAIN` in step 2 is the normal path, not an error. The cost shows up with external names. The name `example.org` has one dot, so with `ndots:5` the library first asks for `example.org.outpost.svc.cluster.local`, `example.org.svc.cluster.local` and `example.org.cluster.local`. Each returns `NXDOMAIN`, and only the fourth query asks for the real name. Many libraries ask for `A` and `AAAA` records at the same time, which doubles the number of queries. A trailing dot, as in `example.org.`, skips the search list and sends one query for each record type.

## What CoreDNS does with a query

CoreDNS is a DNS server built from plugins. Each plugin looks at the query and either answers it, changes it or passes it on to the next plugin. Two plugins do most of the work in a cluster.

For a name that ends in the cluster domain, the `kubernetes` plugin answers. It holds no zone files. It keeps a local cache of Services, EndpointSlices, pods and namespaces that it fills with a watch on the API server, and it builds every answer from that cache. That is why a new Service resolves almost at once, and why CoreDNS needs read access to these objects.

For any other name, the `forward` plugin sends the query to an upstream resolver. In the default Corefile, the upstream is the `/etc/resolv.conf` of the node, so the cluster uses the DNS servers of its host. The `cache` plugin keeps answers for a short time, and the `loop` plugin stops CoreDNS if it finds that it forwards queries to itself.

The CoreDNS logs show what the server does:

```sh
kubectl -n kube-system logs deployment/coredns --tail=20
```

The default Corefile has the `errors` plugin but not the `log` plugin, so the logs list errors and the start-up lines, not each query.

## Reading the symptoms

Each place in the path fails in its own way, and the symptom usually points to the place:

| Symptom | Likely cause |
| --- | --- |
| `NXDOMAIN` for a short name | The client runs in another namespace than the Service |
| A long delay on external names | A high `ndots` adds queries, or the upstream resolver is slow |
| `SERVFAIL` for every name | CoreDNS cannot reach the API server or the upstream resolver |
| A timeout for every name | `kube-dns` has no ready endpoints, or port 53 is blocked |
| A name resolves on the node but not in a pod | The pod uses another DNS policy |

You can now follow a lookup through all three places and tell from the symptom which place failed. The open question is how to change this behavior: what CoreDNS answers for the whole cluster, and what one pod asks for.

## Common pitfalls

> [!WARNING]
> An `NXDOMAIN` for the first search suffix is the normal path for a name with fewer dots than `ndots`; the resolver goes on to the next suffix. The Service is called `kube-dns` even though the pods run CoreDNS. A change of the Corefile does not change `/etc/resolv.conf` in running pods, and both the client and CoreDNS cache answers, so a changed Service can resolve to the old value for a short time.
