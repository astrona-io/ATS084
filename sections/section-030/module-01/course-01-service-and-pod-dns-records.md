---
draft: true
exam_objectives:
- Customizing coreDNS for Services
---
# Service And Pod DNS Records

Kubernetes publishes DNS records for Services and Pods so that clients use names and not addresses. The records are not stored anywhere. CoreDNS builds each answer from the Service and EndpointSlice objects when a query arrives. This part lists the names and the answers for each kind of object.

## The name format

A Service name has four labels followed by the cluster domain:

`<service>.<namespace>.svc.<cluster-domain>`

The default cluster domain is `cluster.local`, so the Service `probe` in the namespace `starfleet` has the full name `probe.starfleet.svc.cluster.local`. A full name that ends in the root is called a Fully Qualified Domain Name (FQDN). The cluster domain is a setting of the kubelet and of CoreDNS, and both must use the same value.

The namespace is part of the name, so two namespaces can have a Service with the same name without a clash. A client in the same namespace may use the short name `probe`. A client in another namespace needs at least `probe.starfleet`.

## ClusterIP Services

For a Service with a cluster IP, a query for the name returns one `A` record with the cluster IP. A query for `AAAA` returns the IPv6 cluster IP when the Service has one. The answer is the same for every client, and it does not list Pod addresses. The load balancing happens later, when the packet reaches the node rules.

The record exists as soon as the Service object exists. It does not depend on ready Pods. A Service without ready endpoints still resolves, and the connection fails after the lookup.

## Named ports and SRV records

When a Service port has a name, CoreDNS also answers `SRV` queries for it. The query name has the form:

`_<port-name>._<protocol>.<service>.<namespace>.svc.<cluster-domain>`

The answer holds the Service name and the port number. For a ClusterIP Service the target is the Service name, and for a headless Service there is one entry for each ready Pod. Clients that read `SRV` records find the port number without a hard-coded value. Most HTTP clients do not use `SRV`, so a plain `A` lookup is the normal case.

## Headless Services

A headless Service has `clusterIP: None`. It has no virtual address and kube-proxy writes no rules for it. A query for its name returns one `A` record for each ready Pod address, in no fixed order. The client sees the Pod addresses and chooses one by itself, so the client is responsible for the balancing.

Headless Services are used when each Pod must be addressed on its own, for example by a database cluster. A headless Service with a selector also publishes a record for each Pod when the Pods set `hostname` and `subdomain`. A StatefulSet does this automatically, and the name has the form `<pod>.<service>.<namespace>.svc.<cluster-domain>`.

A headless Service without a selector returns the addresses of the EndpointSlices that you write by hand. A Service that has a selector and `clusterIP: None` publishes only ready addresses unless it sets `publishNotReadyAddresses: true`.

## ExternalName Services

An ExternalName Service has no selector, no cluster IP and no endpoints. Its `spec.externalName` field holds a DNS name. A query for the Service returns a `CNAME` record that points to that name, and the client then resolves the target.

This is a DNS-only alias. Kubernetes does not proxy the traffic, does not change ports and does not rewrite the HTTP `Host` header. A client that connects over HTTP with TLS sees the target name in the certificate check, not the alias name. The target does not have to be outside the cluster: it can be the full name of another Service.

## Pod records

A Pod has an address record in the form `<ip-with-dashes>.<namespace>.pod.<cluster-domain>`. For the Pod address `10.244.1.7` in `starfleet`, the name is `10-244-1-7.starfleet.pod.cluster.local`. CoreDNS answers this name without looking up a Pod. It converts the dashes back to dots, so the answer is correct for any valid address and does not prove that a Pod exists. This behavior can be turned off in the Corefile.

## Reverse lookups

CoreDNS also answers the reverse zones `in-addr.arpa` and `ip6.arpa` for cluster IPs and Pod addresses. The answer is a pointer (`PTR`) record with the Service name or the Pod name. Tools that log client names use these lookups.

## Overview of the answers

| Object | Query | Answer |
| --- | --- | --- |
| ClusterIP Service | `A` | The cluster IP |
| Headless Service | `A` | One address for each ready Pod |
| ExternalName Service | `A` | A `CNAME` to the external name, then its address |
| Named port | `SRV` | Name and port number |
| Pod address | `A` | The address that the name encodes |

## Try it

In the playground, run these commands from the Pod `shuttle`. They use `curl`, which resolves names with the same library as an application.

```sh
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe:9898/healthz
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe.starfleet.svc.cluster.local:9898/healthz
kubectl -n outpost exec drifter -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe.starfleet:9898/healthz
```

The first call uses the short name from the same namespace. The second uses the full name. The third call comes from another namespace and needs the namespace in the name. Now compare the Service with its EndpointSlices:

```sh
kubectl -n starfleet get service probe
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe
```

## Common pitfalls

> [!WARNING]
> A short name works only in the namespace of the Service. A call to `probe` from `outpost` fails because the search list of `outpost` ends in `outpost.svc.cluster.local`.

- A headless Service does not balance. A client that caches the first address keeps one Pod.
- An ExternalName Service does not change the port or the `Host` header.
- A Pod record proves nothing about the Pod. It only encodes an address.
- A Service that has a name but no ready Pods still resolves.
