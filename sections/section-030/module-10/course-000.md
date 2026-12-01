# Cluster DNS Records And Resolution

A client pod rarely knows the IP address of the Service it calls. It knows a name, such as `probe`, and asks the cluster DNS server for the address. Kubernetes publishes a set of DNS names for Services and pods, and CoreDNS, the DNS server of the cluster, builds each answer from the API objects at the moment a query arrives.

Most DNS problems in a cluster are not CoreDNS failures. They come from a name in the wrong form, a Service of the wrong kind, or a client in a different namespace than the author expected. This module teaches the names first and the lookup path second, so you can tell which of these is the cause.

## What you will learn

After this module, you can:

- write the full DNS name of a Service, of a named port and of a pod;
- explain what a ClusterIP, a headless and an ExternalName Service return to a client;
- give one pod its own stable DNS name with `hostname`, `subdomain` and a headless Service;
- read `/etc/resolv.conf` in a pod and explain every line;
- explain why a name with fewer dots than `ndots` causes extra queries;
- say which part of CoreDNS answers a cluster name and which part forwards other names.

## How the module is laid out

You start with **Service DNS Records**, which lists the answers for each kind of Service, including `SRV` records for named ports and `CNAME` records for ExternalName Services. **Pod DNS Records And Hostnames** then covers the names of single pods: address names, the `hostname` and `subdomain` fields, and `setHostnameAsFQDN`. **How A Pod Resolves A Name** closes the module by following one lookup from the application, through the resolver file of the pod, to CoreDNS and back.

The lab comes after the last part, because it uses all three.

## Before you start

You should know what a Service, a label selector and an EndpointSlice are. An EndpointSlice is the object that lists the pod addresses behind a Service. You should also be able to use `kubectl get`, `kubectl apply` and `kubectl exec`.

A DNS record is one answer that a DNS server returns for a name and a record type. An `A` record holds an IPv4 address, an `AAAA` record holds an IPv6 address, a `CNAME` record points to another name, and an `SRV` record holds a host name and a port number.

## Your playground

Your playground is a two-node `kind` cluster that runs Kubernetes v1.37 with the default network plugin and the default CoreDNS Deployment. The cluster already runs these workloads:

| Namespace | Object | What it is |
| --- | --- | --- |
| `starfleet` | `probe` Deployment, two pods, label `app: probe` | A small web server (podinfo) on port 9898 |
| `starfleet` | `probe` Service | A ClusterIP Service on port 9898, port name `http` |
| `starfleet` | `shuttle` pod | A client pod with `curl` |
| `outpost` | `drifter` pod | A client pod with `curl`, in another namespace |

Start your playground now and keep it running while you read:

<!-- astrona:playground -->
