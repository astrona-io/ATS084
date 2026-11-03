---
draft: true
exam_objectives:
- Understanding kube-proxy and CNI Alternatives
---
# Summary

kube-proxy runs on every node, watches Services and EndpointSlices, and writes rules into the kernel. It does not carry packets. The kernel applies the rules and rewrites the destination of each new connection from the cluster IP to a Pod address. kube-proxy does not create Pod networking, does not run DNS and does not enforce NetworkPolicy.

## What you learned

In iptables mode the rules are chains in the nat table: `KUBE-SERVICES` matches the cluster IP, `KUBE-SVC-` chains choose an endpoint with a probability, and `KUBE-SEP-` chains perform the DNAT. The cost of the lookup grows with the number of Services. IPVS mode uses kernel virtual servers in a hash table. It is deprecated and needs kernel modules. nftables mode uses a table named `kube-proxy` with maps and sets, so the lookup cost is constant and updates are atomic. It needs Kubernetes 1.31 or newer and a kernel of 5.13 or newer.

The mode is set in the `KubeProxyConfiguration` in the ConfigMap `kube-proxy`, and the active mode is readable at `/proxyMode` on port 10249. A change needs a restart of the DaemonSet. To debug a Service, read the cluster IP and the endpoints from the API first, then find them in the node rules. The conntrack table keeps established connections on their chosen Pod, so a rule change affects only new connections.

- kube-proxy programs the kernel and carries no packets.
- The three modes give the same Service behaviour with different cost and tooling.
- Read the active mode from `/proxyMode`, and the requested mode from the ConfigMap.
- Connection tracking keeps existing connections on their Pod.

<!-- astrona:playground:destroy -->
