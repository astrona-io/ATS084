# kube-proxy Rules And Traffic Policies

A cluster IP belongs to no interface. A packet sent to it leaves the client pod with the cluster IP as its destination, and on the node a rule rewrites that destination to the IP address of one ready pod. kube-proxy writes those rules on every node from the Services and their EndpointSlices. When the objects are healthy and a request still fails, often from one node only, the rules are the next place to look.

This part reads the rules for one Service from top to bottom, then the connection tracking table that remembers each rewrite, and ends with two cases where correct rules still surprise people: hairpin traffic and the `Local` traffic policies.

## Which mode kube-proxy runs in

kube-proxy can write its rules with iptables or with nftables. If the configuration does not choose a mode, kube-proxy on Linux uses iptables; a future Kubernetes release will change the default to nftables. In a cluster built with kubeadm, like this kind cluster, the mode is in the `kube-proxy` ConfigMap, and kube-proxy logs the mode it uses when it starts:

```sh
kubectl -n kube-system get configmap kube-proxy -o jsonpath='{.data.config\.conf}' | grep mode
kubectl -n kube-system get pods -l k8s-app=kube-proxy -o wide
```

An empty `mode` value means the default, iptables. The second command shows one kube-proxy pod per node. A kube-proxy pod that restarts often, or logs repeated errors when it syncs its rules, leaves its node with old or missing rules; compare its restart count with the pods on other nodes and read its log with `kubectl -n kube-system logs <pod>`.

## Follow the iptables chains of a Service

In iptables mode, kube-proxy writes a chain of rules in the `nat` table for each Service. Start a node debug pod with the `sysadmin` profile, so that `chroot /host` can run the node's own `iptables-save`:

```sh
NODE=$(kubectl -n starfleet get pod -l app=probe -o jsonpath='{.items[0].spec.nodeName}')
kubectl -n starfleet debug "node/$NODE" --image=busybox:1.36.1 --profile=sysadmin -- sleep 600
DEBUGGER=$(kubectl -n starfleet get pods -o name | grep node-debugger)
kubectl -n starfleet wait --for=condition=Ready "$DEBUGGER" --timeout=120s
kubectl -n starfleet exec "$DEBUGGER" -- chroot /host iptables-save -t nat | grep 'starfleet/probe'
```

kube-proxy puts the namespace and name of the Service into a comment on each rule, so the `grep` finds every rule of the `probe` and `probe-edge` Services. Read them as three steps, from the top:

1. **`KUBE-SERVICES`** has one rule for each cluster IP and port. It matches the destination (`-d <cluster IP>/32`), the protocol and the port (`--dport 9898`), and jumps (`-j`) to a chain named `KUBE-SVC-<hash>`.
2. **`KUBE-SVC-<hash>`** has one rule for each ready endpoint. With several endpoints, every rule except the last uses `-m statistic --mode random --probability`, so each endpoint gets an equal share of new connections. Each rule jumps to a `KUBE-SEP-<hash>` chain.
3. **`KUBE-SEP-<hash>`** is one endpoint. Its `DNAT` rule rewrites the destination with `--to-destination <pod IP>:9898`.

![Diagram: kube-proxy iptables chains from KUBE-SERVICES to a KUBE-SVC chain to KUBE-SEP chains, and the REJECT rule for a Service without endpoints](images/kube-proxy-chain.svg)

The drawing shows the walk for a Service with two endpoints, next to the rule for a Service with none. A missing `KUBE-SERVICES` rule for a healthy Service means kube-proxy on that node did not sync. A `KUBE-SVC` chain with fewer rules than ready endpoints means the node has an old view of the EndpointSlice.

## What a Service without endpoints looks like

When a Service port has no ready endpoint, kube-proxy writes no `KUBE-SVC` chain for it. It adds a rule in the `filter` table that rejects the connection instead, with a comment that ends in `has no endpoints`. That rule is why such a Service answers with a fast refused connection, not a timeout. See it by scaling `probe` to zero for a moment:

```sh
kubectl -n starfleet scale deployment probe --replicas=0
kubectl -n starfleet exec "$DEBUGGER" -- chroot /host iptables-save -t filter | grep 'has no endpoints'
kubectl -n starfleet scale deployment probe --replicas=1
```

The output shows a `REJECT` rule with the comment `starfleet/probe has no endpoints` for the cluster IP of `probe`, and similar rules for `probe-edge`. kube-proxy needs a moment to sync, so run the `grep` again if it prints nothing. The last command brings the pod back.

In nftables mode, the same logic lives in the table `kube-proxy` of the `ip` and `ip6` families. `nft list table ip kube-proxy` prints it. The chain and map names contain the namespace, the Service name and the port, so search for the Service name in the same way.

## Connection tracking remembers the rewrite

The kernel's connection tracking table, conntrack, records every connection with its original and rewritten addresses. Only the first packet of a connection goes through the kube-proxy rules; every later packet follows the conntrack entry. Read the entries for the cluster IP from a node debug pod with the `netshoot` image, which has the `conntrack` tool; the `netadmin` profile gives it the capability to read the table:

```sh
CLUSTER_IP=$(kubectl -n starfleet get service probe -o jsonpath='{.spec.clusterIP}')
kubectl -n starfleet debug "node/$NODE" --image=nicolaka/netshoot:v0.17@sha256:7c6d613e96cbd29bc74f2d1d35035eeb2ec5e7b1cfbbc3277bd697bc3db7b40a --profile=netadmin -- sh -c "sleep 5; conntrack -L -d $CLUSTER_IP"
```

Send a request from `shuttle` within those five seconds, then read the output with `kubectl -n starfleet logs` and the name of the new `node-debugger-…` pod. Each entry shows the original direction, from the client pod to the cluster IP, and the reply direction, from the pod IP back to the client. An entry marked `[UNREPLIED]` is a connection whose first packet got no answer.

Old entries cause one classic fault. A UDP "connection" has no end, so its entry stays until it times out. If the backend pod of a UDP Service is replaced, the old entry can keep sending packets to an address that no longer exists. kube-proxy deletes the UDP entries of removed endpoints itself; when you suspect it missed one, `conntrack -D -p udp --orig-dst <cluster IP>` deletes them by hand.

## Hairpin traffic: a pod that calls itself

Look again at the `KUBE-SEP` chain in the first output. Besides the `DNAT` rule, it has a rule that matches the pod's own address as the source (`-s <pod IP>/32`) and jumps to `KUBE-MARK-MASQ`. That rule handles hairpin traffic: a pod that sends a request to its own Service and is chosen as the backend. The packet must leave the pod and come back on the same interface, and the source address is rewritten so the reply goes back the same way.

This only works when the network plugin allows a packet to return on the interface it came from. For bridge-based networks in iptables mode, the kubelet option `--hairpin-mode` must be `hairpin-veth` or `promiscuous-bridge`. The symptom of a broken hairpin setup is specific: a pod reaches its Service in most attempts, and times out only when the rules choose the pod itself. With one replica it fails every time, while every other pod reaches the same Service.

## The Local traffic policies

Two Service fields tell kube-proxy to send traffic only to endpoints on the same node. Both can make a correct Service fail on some nodes.

`internalTrafficPolicy: Local` applies to traffic from pods to the cluster IP. A pod on a node with no ready endpoint of the Service gets no answer: kube-proxy drops the traffic instead of sending it to another node.

`externalTrafficPolicy: Local` applies to traffic from outside the cluster, through a node port or a load balancer. A node without a local endpoint drops it. In exchange, the client's own source IP address reaches the pod, because the packet is not rewritten for another hop. A load balancer learns which nodes to use from the `healthCheckNodePort`: kube-proxy on each node answers on that port with HTTP 200 when the node has a local endpoint, and with 503 when it has none.

The playground Service `probe-edge` uses this policy. kind has no load balancer controller, so its external IP stays pending, but the node port and the health check port work. Send a request to the health check port of each node:

```sh
HEALTH_PORT=$(kubectl -n starfleet get service probe-edge -o jsonpath='{.spec.healthCheckNodePort}')
for node_ip in $(kubectl get nodes -o jsonpath='{.items[*].status.addresses[?(@.type=="InternalIP")].address}'); do
  kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w "$node_ip %{http_code}\n" "http://$node_ip:$HEALTH_PORT/"
done
```

The worker node, which runs the `probe` pod, answers `200`. The control-plane node has no local endpoint and answers `503`. A request to the node port of `probe-edge` on the control-plane node gets no answer at all. That is the policy working as designed, not a fault, and a load balancer that reads the health check never sends traffic there.

Remove the node debug pods when you are done:

```sh
kubectl -n starfleet get pods -o name | grep node-debugger | xargs kubectl -n starfleet delete
```

You can now follow a cluster IP through the kube-proxy chains to a pod address, see the rule that rejects traffic to an empty Service, read the conntrack entry of a connection, and explain why hairpin traffic and the `Local` policies make a Service fail for some clients or nodes only.

## Common pitfalls

> [!WARNING]
> Do not read the rules on a node other than the one the failing client runs on; each node has its own copy. Do not call a timeout on a `Local` Service a fault before you check whether the node has a local endpoint. Do not flush iptables or delete kube-proxy chains by hand: kube-proxy writes them again, and a flush breaks every Service on the node. And remember that an existing connection keeps following its conntrack entry after you fix a rule.
