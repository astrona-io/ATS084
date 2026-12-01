# Summary

kube-proxy runs on every node, watches Services and EndpointSlices, and writes rules into the kernel of its node. It carries no packets itself. The kernel applies the rules and rewrites the destination of each new connection from the cluster IP to the address of one ready pod. kube-proxy does not build the pod network, does not run DNS and does not enforce NetworkPolicy.

The three Linux modes give the same Service behaviour with different structures. In iptables mode, the default in Kubernetes v1.37, the rules are chains in the `nat` table: `KUBE-SERVICES` matches the cluster IP, a `KUBE-SVC-` chain picks an endpoint with a probability, and a `KUBE-SEP-` chain performs the destination translation, so the lookup cost grows with the number of Services. IPVS mode keeps virtual servers in a hash table; it has been deprecated since v1.35, is disabled by default from v1.40 and removed in v1.43. nftables mode writes a table named `kube-proxy` with maps and sets; it has been generally available since v1.33 and needs a kernel of 5.13 or newer.

Moving to nftables changes a few defaults. Node ports answer only on the primary node addresses, no firewall accept rules are added, there is no workaround for the conntrack bug of kernels before 6.1 unless you set `--conntrack-tcp-be-liberal`, and node ports on localhost need a feature gate. Because a future release will change the default mode, every cluster should state its mode explicitly.

The mode comes from `--proxy-mode` or the `mode` field of the `KubeProxyConfiguration`, which a kubeadm cluster keeps in the ConfigMap `kube-proxy`. The pods read it only at start, so a change needs a restart of the DaemonSet, and the active mode is readable at `/proxyMode` on port 10249 and in the start-up logs. To debug a Service, read the cluster IP and the ready endpoints from the API first, then find them in the rules of the node where the client runs. The conntrack table keeps an established connection on the pod it chose, so a rule change affects only new connections.

<!-- astrona:playground:destroy -->
