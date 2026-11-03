---
draft: true
exam_objectives:
- Understanding kube-proxy and CNI Alternatives
---
# Reading kube-proxy State

When a Service does not answer, the cluster objects can look correct while the node rules are wrong or old. To tell the two apart, you must be able to read what kube-proxy actually configured. This part shows where the mode is set, how to follow one Service through the rules and how connection tracking affects a connection after a change.

## Where the configuration lives

On a kubeadm-based cluster, which includes kind, kube-proxy reads a configuration file from the ConfigMap `kube-proxy` in `kube-system`. The file `config.conf` is a `KubeProxyConfiguration` object. Its important fields are `mode`, which selects iptables, ipvs or nftables, and `clusterCIDR`, which tells kube-proxy which addresses belong to Pods. Other fields tune sync periods, the IPVS scheduler and the node port addresses.

A change to the ConfigMap does not apply to running Pods. The Pods read the file at start, so you must restart the DaemonSet after you change it.

```sh
kubectl -n kube-system rollout restart daemonset/kube-proxy
kubectl -n kube-system rollout status daemonset/kube-proxy
```

The kube-proxy Pod also exposes its state on port 10249. The path `/proxyMode` returns the active mode as plain text. This is the most direct way to read the mode that is in use, as opposed to the mode that the file asks for.

## Following one Service through the rules

Start from the objects. Read the cluster IP and the endpoint addresses, then look for them in the node rules.

<!-- astrona:playground:renew -->

```sh
kubectl -n starfleet get service probe -o jsonpath='{.spec.clusterIP}{"\n"}'
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe -o jsonpath='{range .items[*].endpoints[*]}{.addresses[0]}{"\n"}{end}'
```

Then print the nftables table on a node and search for the cluster IP. On a node container named `astro-ats-084-playground-020-01-worker`:

```sh
docker exec astro-ats-084-playground-020-01-worker nft list table ip kube-proxy | grep -n "<CLUSTER_IP>"
```

Replace `<CLUSTER_IP>` with the address you read. The match shows an element in a map that names a chain for the Service. List that chain and you find the endpoint addresses and ports as DNAT targets. In iptables mode you do the same with `iptables-save -t nat | grep <CLUSTER_IP>`, then you follow the `KUBE-SVC-` chain and its `KUBE-SEP-` chains.

Two checks come out of this. The cluster IP must appear in the rules, or kube-proxy has not seen the Service. Every endpoint address of the slice must appear as a target, or the node has stale rules. If the rules are missing on one node only, look at the kube-proxy Pod on that node.

## Connection tracking

The kernel keeps a connection tracking table, called conntrack. When the first packet of a connection hits a DNAT rule, the kernel records the original destination and the chosen Pod address. Later packets of the same connection use the record and skip the rules. The reply packets use the record in reverse, so the client sees replies from the cluster IP.

This has two effects. First, a change of the rules does not move existing connections: a connection to a Pod that was removed from the endpoints keeps using the record until it ends or times out. Second, UDP has no connection setup, so a record can point at a Pod that no longer exists. kube-proxy deletes the UDP records of removed endpoints to avoid this.

```sh
docker exec astro-ats-084-playground-020-01-worker conntrack -L 2>/dev/null | grep 9898
```

The `conntrack` tool may not exist in the node image. If the command prints nothing, the tool is missing or no connection is active. Run a request from `shuttle` first, then run the command again.

## The health and metrics ports

kube-proxy listens on port 10256 for a health check that reports whether it has synced its rules recently, and port 10249 for metrics and `/proxyMode`. The health check on 10256 is what a cloud load balancer uses for `externalTrafficPolicy: Local` Services, together with the `healthCheckNodePort` of the Service.

The metrics include the time of the last successful sync and the number of rule updates. A sync time that is far in the past means that kube-proxy is stuck, and changes to Services are not reaching the node. You now know where the Service state lives in each layer.

## Reading the logs

The logs of the kube-proxy Pod on the affected node show the start-up decisions. They name the detected IP family, the proxy mode that the Pod chose and any error from the kernel interface. A failure to load a rule set appears here first.

```sh
kubectl -n kube-system get pods -l k8s-app=kube-proxy -o wide
kubectl -n kube-system logs daemonset/kube-proxy --tail=50
```

The label `k8s-app=kube-proxy` is set by kubeadm. The `-o wide` output shows which node each Pod runs on, so you can pick the Pod of the node that has the problem. The `logs daemonset/kube-proxy` form reads from one Pod of the DaemonSet only, so name the Pod when you need a specific node.

## A repeatable check

A short routine finds most faults in the proxy layer. First confirm that the DaemonSet has one ready Pod for each node. Then read the active mode and compare it with the file. Then pick one Service, read its cluster IP and endpoint addresses, and confirm both appear in the rules of the node where the client runs.

If the cluster IP is missing from the rules, check that the Pod of kube-proxy on that node is running and has synced. If an endpoint is missing, check the readiness of the Pod and the EndpointSlice, because kube-proxy only adds ready endpoints. If everything is present, the fault is in the Pod, in a policy or in the network between nodes.

## Reading the active mode

The metrics port of kube-proxy listens on the loopback address of the node by default, so you cannot reach it from another Pod. Read it from inside the node container instead.

```sh
docker exec astro-ats-084-playground-020-01-worker curl -s http://127.0.0.1:10249/proxyMode
```

The answer is the name of the mode, for example `nftables`. Compare it with the `mode` line of the ConfigMap. The two values should agree. A difference means that the ConfigMap changed after the Pods started, or that kube-proxy could not use the requested mode.

The node image may not contain `curl`. If the command fails for that reason, read the kube-proxy log lines at start-up, which name the proxier that was created.

## Checking one node at a time

Services are programmed on every node separately. One node can have correct rules while another node has old rules, for example after its kube-proxy Pod restarted. A request from a Pod on the healthy node then works and the same request from the other node fails.

When a Service works from some Pods and not from others, group the failing clients by node. Use `kubectl get pods -o wide` to read the node of each client. If all failing clients share one node, read the kube-proxy Pod of that node.

## Common pitfalls

> [!WARNING]
> The mode in the ConfigMap is a request. If the kernel lacks support, kube-proxy can fall back or fail, so read `/proxyMode` and the Pod logs. Also, a rule change never kills an established connection, so a test with an old connection can mislead you: open a new connection.
