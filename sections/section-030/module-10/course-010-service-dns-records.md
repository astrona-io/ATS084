# Service DNS Records

A Service gives a group of pods one stable name, and clients use that name instead of pod addresses that change on every restart. The name only helps if you know its exact form and what the answer contains. A ClusterIP Service, a headless Service and an ExternalName Service all have a name of the same form, but each one returns a different kind of answer, and that difference decides who balances the traffic and where the client connects.

Kubernetes does not store these records anywhere. CoreDNS, the DNS server of the cluster, watches Services and EndpointSlices through the API server and builds each answer from them when a query arrives. A new Service therefore resolves as soon as CoreDNS has seen it, usually within a second or two.

## The name of a Service

Start with the Service `probe` in the namespace `starfleet` of your playground. From the `shuttle` pod in the same namespace, call it by its short name and by its full name:

```sh
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe:9898/healthz
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe.starfleet.svc.cluster.local:9898/healthz
```

Both commands print `200`, the HTTP status code for success. The second command uses the full form of the name:

`<service>.<namespace>.svc.<cluster-domain>`

The cluster domain is the DNS suffix of the whole cluster. Its default value is `cluster.local`. It is set twice, in the kubelet configuration and on the `kubernetes` line of the CoreDNS configuration file, and both values must match. A name that lists every label up to the cluster domain is a Fully Qualified Domain Name (FQDN), a name that does not depend on where the client runs.

The namespace is part of the name, so two namespaces can each have a Service called `probe` without a clash. The short name `probe` works only from pods in `starfleet`. A pod in another namespace must write at least `probe.starfleet`. The reason lies in the resolver file of the pod, which adds the namespace of the client to short names.

## ClusterIP Services

A ClusterIP Service has a virtual address, the cluster IP, that kube-proxy or the network plugin turns into packet rules on each node. A DNS query for the name of such a Service returns one `A` record with the cluster IP, and an `AAAA` query returns the IPv6 cluster IP when the Service has one. Every client gets the same answer. The DNS answer never lists pod addresses; the node rules pick a pod later, when the packet leaves the client.

You can see this with `curl`, which reports the address it connected to:

```sh
kubectl -n starfleet get service probe
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{remote_ip}\n' http://probe:9898/healthz
```

The address that `curl` prints is the value in the `CLUSTER-IP` column, not the address of a `probe` pod.

The record exists as long as the Service object exists, even when no pod is ready. A Service without ready endpoints still resolves, and the connection fails after the lookup. When a name resolves and the call still fails, look at the EndpointSlices, not at DNS.

## Headless Services

A headless Service is a Service with `clusterIP: None`. It has no virtual address, and the node rules do nothing for it. A query for its name returns one `A` record for each ready pod behind it, in no fixed order. The client receives the pod addresses and picks one by itself, so the client, not the cluster, does the balancing.

Create one in the playground. Save this as `service-probe-pods.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe-pods
  namespace: starfleet
spec:
  clusterIP: None
  selector:
    app: probe
  ports:
  - name: http
    protocol: TCP
    port: 9898
    targetPort: 9898
```

Apply it, then call the new name and list the EndpointSlice:

```sh
kubectl apply -f service-probe-pods.yaml
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{remote_ip}\n' http://probe-pods:9898/healthz
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe-pods
```

This time `curl` prints the address of one of the `probe` pods, and the address is one of those listed in the EndpointSlice. Run the call a few times; the address can change, because CoreDNS returns the records in a new order.

A headless Service lists only ready pods. To also publish pods that are not ready yet, for example the members of a database cluster that must find each other while they start, set `publishNotReadyAddresses: true` on the Service. A headless Service without a selector has no EndpointSlices created for it; CoreDNS then answers from EndpointSlices that you write yourself.

## Named ports and SRV records

When a Service port has a name, CoreDNS also answers Service records (`SRV`), which return a host name and a port number. The query name for the `http` port of `probe` is:

`_http._tcp.probe.starfleet.svc.cluster.local`

The first label is the port name and the second is the protocol, each with a leading underscore. For a ClusterIP Service, the answer holds the port number and the name of the Service, `probe.starfleet.svc.cluster.local`. For a headless Service, the answer holds one entry for each ready pod, with the port number and a host name for that pod. A client that reads `SRV` records can find the port without a fixed number in its configuration. Most HTTP clients do not use `SRV`, so a plain address lookup stays the normal case, but some databases and service discovery libraries rely on it.

## ExternalName Services

An ExternalName Service has no selector, no cluster IP and no endpoints. Its `spec.externalName` field holds another DNS name. A query for the Service returns a `CNAME` record that points to that name, and the resolver of the client then looks up the target.

The target does not have to be outside the cluster. Here, a Service in `outpost` becomes a local alias for `probe` in `starfleet`. Save this as `service-probe-alias.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe-alias
  namespace: outpost
spec:
  type: ExternalName
  externalName: probe.starfleet.svc.cluster.local
```

Apply it and call the alias from `drifter`:

```sh
kubectl apply -f service-probe-alias.yaml
kubectl -n outpost exec drifter -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe-alias:9898/healthz
```

The call prints `200`. CoreDNS answered `probe-alias.outpost.svc.cluster.local` with a `CNAME` to `probe.starfleet.svc.cluster.local` and then the cluster IP of `probe`.

This is an alias in DNS only. Kubernetes does not proxy the traffic, does not change the port and does not change the HTTP `Host` header, so the client still connects to port 9898 and still sends `probe-alias` as the host. A server that checks the host name, or a TLS certificate that names only the target, can reject the call even though the lookup worked. Always write the target as a full name: a short target such as `probe` would be expanded in the namespace of the client, where no `probe` exists.

## The answers side by side

The picture below puts the three kinds of Service next to each other.

![Diagram: the DNS answer for a ClusterIP, a headless and an ExternalName Service](images/service-record-answers.svg)

A ClusterIP Service returns one virtual address, a headless Service returns the ready pod addresses, and an ExternalName Service returns another name.

| Object | Query | Answer |
| --- | --- | --- |
| ClusterIP Service | `A` or `AAAA` | The cluster IP |
| Headless Service | `A` or `AAAA` | One address for each ready pod |
| ExternalName Service | any | A `CNAME` to `spec.externalName` |
| Named Service port | `SRV` | Port number and a host name |

You now know what each kind of Service puts into DNS and who balances the traffic in each case. Services are not the only objects with names, though. A single pod can also have a name of its own, and that is what a database member or a peer in a cluster needs.

## Common pitfalls

> [!WARNING]
> A short name works only in the namespace of the Service; a client in another namespace needs at least `<service>.<namespace>`. A headless Service does no balancing, so a client that caches the first address keeps talking to one pod. An ExternalName Service changes neither the port nor the `Host` header, and its target must be a full name. A Service with no ready pods still resolves, so a working lookup does not prove that the Service has endpoints.
