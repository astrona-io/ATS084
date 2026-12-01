# Customizing The Corefile And Pod DNS

The default DNS setup of a cluster fits most workloads, and some clusters need more. A team may want to keep an old host name working after a move, send a company domain to its own DNS server, pin a legacy system to a fixed address, or cut the number of queries that one busy workload sends. Each of these changes is made in one of two places.

Cluster-wide behavior lives in the Corefile, the configuration file of CoreDNS, which is stored in the ConfigMap `coredns` in `kube-system`. A change there affects every pod. The behavior of one workload lives in the `dnsPolicy` and `dnsConfig` fields of its pod, which the kubelet turns into the resolver file of that pod. This module covers both, and the habit of changing CoreDNS without breaking it.

## What you will learn

After this module, you can:

- name the job of each plugin in the default Corefile and say which ones must stay;
- edit the `coredns` ConfigMap safely: save a copy, change it, read the logs and restore the copy if needed;
- add a rewrite rule, a stub zone as an extra server block, and host entries with `fallthrough`;
- choose between the four DNS policies of a pod, including `ClusterFirstWithHostNet` and `None`;
- set `dnsConfig` fields and lower `ndots` for one workload;
- explain what more CoreDNS replicas, `autopath` and NodeLocal DNSCache change.

## How the module is laid out

You start with **The Corefile And Its Plugins**, which reads the default file line by line and shows how a change reaches the running CoreDNS pods. **Rewrite Rules, Stub Zones And Host Entries** then uses that editing loop for three common changes. **Pod DNS Policy And Tuning** closes the module with the DNS settings of a single pod and the ways to reduce the load on cluster DNS.

The lab comes after the last part, because it combines Corefile changes with a tuned pod.

## Before you start

You should know how a pod resolves a name: the kubelet writes `/etc/resolv.conf` with the cluster IP of the `kube-dns` Service as nameserver, a search list that starts with the namespace of the pod, and `ndots:5`, and CoreDNS answers cluster names from Services and pods. You should also be able to use `kubectl edit`, `kubectl apply` and `kubectl logs`.

## Your playground

Your playground is a two-node `kind` cluster that runs Kubernetes v1.35 with the default network plugin and the default CoreDNS Deployment. You change its Corefile freely; nothing else depends on it. The cluster already runs these workloads:

| Namespace | Object | What it is |
| --- | --- | --- |
| `starfleet` | `probe` Deployment, two pods, label `app: probe` | A small web server (podinfo) on port 9898 |
| `starfleet` | `probe` Service | A ClusterIP Service on port 9898, port name `http` |
| `starfleet` | `shuttle` pod | A client pod with `curl` |
| `outpost` | `drifter` pod | A client pod with `curl`, in another namespace |
| `kube-system` | `coredns` Deployment and ConfigMap | The DNS server of the cluster and its Corefile |

Start your playground now and keep it running while you read:

<!-- astrona:playground -->
