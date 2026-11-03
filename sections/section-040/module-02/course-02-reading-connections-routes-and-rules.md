---
draft: true
exam_objectives:
- Troubleshooting Service Network Traffic
---
# Reading Connections, Routes And Rules

A debug shell is only useful if you know which output answers which question. This part lists the commands for each layer, what a normal result looks like and what a fault looks like. The commands work in an ephemeral container or in a node debug Pod, as long as the image contains the tool.

## Name resolution

`nslookup NAME` and `dig NAME` ask the resolver for a name and print the answer. Both read `/etc/resolv.conf` of the Pod when run in an ephemeral container. Compare three queries: the short name, the full name and a name with a trailing dot. If the full name works and the short name fails, the search list is the cause. `dig +search NAME` applies the search list, and `dig` without that option does not, so the two commands can disagree on purpose.

To ask one server directly, add its address: `dig @10.96.0.10 probe.starfleet.svc.cluster.local`. If that works and the plain query fails, the Pod resolver file is wrong. If it fails, CoreDNS or the path to it is at fault.

## Connections to a Service

`curl -v URL` prints the address that the name resolved to, the connection attempt and the response headers. Use it to separate a name fault from a connection fault from an application answer. Add `--max-time 5` so that a dropped packet ends in a timeout and not in a long wait. Use `curl --resolve NAME:PORT:ADDRESS URL` to force a name to an address and to test one Pod or one node.

`nc -zv HOST PORT` tests a TCP connection and nothing more. It tells you whether a handshake completes, which is the question for a firewall or a port mismatch.

## Listeners and sockets

`netstat -tln` or `ss -tln` list the TCP sockets in the listening state of the namespace where you run them. Run it in the server Pod. The local address column shows what the socket accepts: `0.0.0.0:9898` accepts connections to any address of the Pod, and `127.0.0.1:9898` accepts only calls from inside the Pod. The second form explains a refused connection from other Pods.

Without the option `-l`, the commands list established connections, so you can see which peers are connected and in which state. Many sockets in `SYN_SENT` mean that the client sends and gets no answer.

## Addresses and routes

`ip addr` shows the interfaces and addresses of the namespace, and `ip route` shows the routes. A Pod normally has one interface with the Pod address and a default route to the gateway of the node. The `ip route get ADDRESS` command shows which route a packet to that address uses, and it is useful on a node to check that the destination Pod range goes to the right interface or tunnel. `ip neigh` lists the neighbor entries of the layer 2 neighbors.

On a node, the routes show how the network plugin connects nodes. A missing route to the Pod range of another node explains a failure that depends on the node.

## Packets

`tcpdump -ni any host ADDRESS and port PORT` captures packets for one address and port. Run it in the namespace where you want to see the traffic. For a Service call, capture in the client Pod to see the SYN to the cluster IP, and capture on the node to see the packet to the Pod address after the destination was changed. If the SYN leaves the client and does not appear on the node, the packet was dropped between them. If it appears with the Pod address, the node rules worked.

The option `-n` stops name lookups, which keeps the capture quick and avoids extra DNS traffic that would pollute the result.

## Service rules and connection tracking on a node

On a node that runs kube-proxy in iptables mode, `iptables-save -t nat` lists the rules and the `KUBE-SVC-` chain of the Service shows the endpoints. In nftables mode, `nft list ruleset` shows the same data in tables and maps. For the cluster IP of your Service, search the output: `iptables-save -t nat | grep CLUSTER_IP`. A Service with no endpoints has a rule that rejects the connection instead of a chain with endpoints.

`conntrack -L` lists tracked connections with their original and translated addresses. A connection to a cluster IP appears with the Pod address as its reply destination. Entries that stay in `UNREPLIED` point to a lost reply.

## A worked order for a fault that depends on the node

Suppose a client Pod on one node cannot reach a Service, while a client on another node can. Work through these steps in order.

1. Call the Pod address of one endpoint from the failing client. If it works, the path between nodes is fine, and the fault is in the Service rules of the failing node.
2. If the Pod address fails, run `ip route get POD_ADDRESS` on the failing node. A wrong or missing route explains the failure.
3. On the failing node, read the kube-proxy logs and the rules for the cluster IP. A node without the rule has a stopped or crashing kube-proxy.
4. Capture on the failing node with `tcpdump`. A packet that leaves for the other node and gets no reply points to the other node or to a firewall between them.

Each step removes one possibility, so you end with one cause and one place to repair.

## Reading the kube-proxy logs

On a node problem, read the logs of the kube-proxy Pod on that node with `kubectl -n kube-system logs POD`. Look for errors about the rules that it could not write, for the proxy mode that it selected and for a failure to reach the API server. A kube-proxy that starts and then logs repeated sync errors leaves the node with old or missing rules. Compare its restart count in `kubectl get pods -n kube-system -o wide` with the other nodes.

## Matching the output to the fault

| What you see | What it means |
| --- | --- |
| Listener on `127.0.0.1` only | The application must bind to a wider address |
| No listener on the target port | Wrong target port or the application is down |
| SYN seen at the client, not at the node | Dropped on the path between them |
| SYN seen with the Pod address at the node | Service rules work, the fault is after the node |
| No rule for the cluster IP on the node | kube-proxy or the data path of the plugin is not running there |

## Try it

From an ephemeral container in the Pod, test the Service and the name:

```sh
POD=$(kubectl -n starfleet get pod -l app=probe -o jsonpath='{.items[0].metadata.name}')
kubectl -n starfleet exec $POD -c inspector -- nslookup probe.starfleet.svc.cluster.local
kubectl -n starfleet exec $POD -c inspector -- wget -q -O /dev/null -T 5 http://probe.starfleet:9898/healthz
kubectl -n starfleet exec $POD -c inspector -- netstat -tn
```

The `busybox` image has `nslookup`, `wget` and `netstat`, and it has no `curl`, `dig` or `tcpdump`. Check which tools an image has before you rely on it.

## Common pitfalls

> [!WARNING]
> A tool shows only its own namespace. A `netstat` that you run on the node does not list the sockets of a Pod.

- A capture on the wrong interface or namespace shows nothing and looks like a drop.
- `nslookup` and `dig` apply the search list differently, so compare them with care.
- Packets for a Service address are visible with the cluster IP only before the destination is changed.
- Tools differ between images, so the same command can fail for lack of the tool.
