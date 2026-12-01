# Summary

The Kubernetes API server allocates every cluster IP. It takes addresses from the Service ranges of the cluster. Since Kubernetes v1.33, each range is a ServiceCIDR object in `networking.k8s.io/v1`, and the control plane creates the first one, named `kubernetes`, from the `--service-cluster-ip-range` flag. Each allocated address is an IPAddress object whose name is the address and whose `parentRef` names the Service that owns it. Because names are unique, two Services can never share an address.

You can let the API server pick an address, or set `spec.clusterIP` yourself. The API server splits each range into a lower static band and an upper dynamic band, and fills the dynamic band first. A fixed address belongs in the static band, so that a dynamic Service does not take it first. A fixed address must lie inside a ServiceCIDR and must be free, or the Service is rejected.

To get more Service addresses, you create another ServiceCIDR instead of changing the API server flag. Its `spec.cidrs` is immutable and holds at most one range per family. The finalizer `networking.k8s.io/service-cidr-finalizer` keeps a ServiceCIDR alive while IPAddress objects still depend on it; its `Ready` condition then turns `False` with the reason `OrphanIPAddress`.

In a dual-stack cluster, nodes, the network plugin, the API server, the controller manager and kube-proxy all work with an IPv4 and an IPv6 range, and every pod has one address of each family in `status.podIPs`. Each Service chooses its families with `ipFamilyPolicy` and `ipFamilies`, and its addresses appear in `clusterIPs`, with `clusterIP` holding the first. A Service can move from single-stack to dual-stack and back, but its primary family never changes. The EndpointSlices of a dual-stack Service hold one address family each.

Key facts to remember:

- With no family fields set, a Service is `SingleStack` in the family of the first Service range.
- `RequireDualStack` fails on a single-stack cluster; `PreferDualStack` falls back to one address.
- Going back to `SingleStack` keeps only the first cluster IP.
- A headless Service with a selector stays single-stack unless you set `ipFamilyPolicy`.

<!-- astrona:playground:destroy -->
