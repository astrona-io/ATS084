# Summary

Kubernetes publishes DNS names for Services and pods, and CoreDNS builds each answer from the API objects when a query arrives. Every Service name has the form `<service>.<namespace>.svc.<cluster-domain>`, and the kind of Service decides the answer. A ClusterIP Service returns its virtual address, and the node rules choose a pod. A headless Service returns the addresses of its ready pods, and the client chooses. An ExternalName Service returns a `CNAME` to another name and changes nothing else about the connection. Named ports add `SRV` records that carry the port number.

A single pod can have a stable name of its own. The `hostname` and `subdomain` fields choose the name, and a headless Service with the same name as the subdomain makes CoreDNS publish it, as long as the pod is ready and selected. A StatefulSet uses the same mechanism for its members. With `setHostnameAsFQDN`, the container also sees the full name as its host name, within the 64-character limit of Linux. Address names under `pod.<cluster-domain>` exist for any address and prove nothing about a pod.

On the client side, the kubelet writes `/etc/resolv.conf` with the cluster IP of the `kube-dns` Service, a search list that starts with the namespace of the pod, and `ndots:5`. A name with fewer dots than `ndots` is tried with each search suffix first, so a short name finds a Service in the same namespace, a name with a namespace finds a Service anywhere, and an external name costs several failed queries unless it ends in a dot. CoreDNS answers cluster names with the `kubernetes` plugin and forwards all other names upstream.

- A short name works only in the namespace of the Service.
- A headless Service leaves the choice of pod to the client.
- A pod name needs `hostname`, `subdomain` and a matching headless Service.
- A change of the Corefile does not change the resolver file of a running pod.

<!-- astrona:playground:destroy -->
