# Reading Connections, Routes And Packets

A debug shell only helps if you know which output answers which question. This part goes through the layers of a Service request in the order the packet meets them: the name, the connection, the listening socket, the routes and finally the packets themselves. For each layer, you see the command, what a healthy result looks like and what a fault looks like.

The `busybox` image has `nslookup`, `wget` and `netstat`, but no `curl`, `dig`, `ss` or `tcpdump`. The `nicolaka/netshoot` image is built for network troubleshooting and has all of them. Add it as an ephemeral container to the `shuttle` client pod. The `netadmin` profile gives it the capabilities that `tcpdump` needs:

```sh
kubectl -n starfleet debug shuttle --image=nicolaka/netshoot:v0.17@sha256:7c6d613e96cbd29bc74f2d1d35035eeb2ec5e7b1cfbbc3277bd697bc3db7b40a --profile=netadmin -c netshoot -- sleep 3600
```

The image is large, so the container can take a minute to start the first time. All commands below run in this container, in the network namespace of `shuttle`.

## The name and the connection

`curl -v` prints each step of a request: the address the name resolved to, the TCP connection, the request and the response headers. That one output separates a name fault from a connection fault from an application answer. `dig` asks the DNS server directly and prints the full answer:

```sh
kubectl -n starfleet exec shuttle -c netshoot -- curl -v -m 5 -o /dev/null http://probe:9898/healthz
kubectl -n starfleet exec shuttle -c netshoot -- dig +search +short probe
```

The `curl` lines that start with `*` show the address it connected to, which is the cluster IP of the `probe` Service, and the lines with `<` show the response headers with the status `200`. `dig +search` applies the search list of the pod, so the short name `probe` resolves; plain `dig probe` does not apply the search list and finds nothing. When `curl` fails, the last `*` line names the stage: a resolve error, a refused connection or a timeout.

## Sockets in the server and the client

`ss` lists the sockets of the namespace it runs in. `ss -tln` lists the TCP sockets in the listening state, with numeric addresses. Run it in the server pod to see what the application accepts. The local address column decides who can connect: `0.0.0.0:9898` or `*:9898` accepts connections to every address of the pod, while `127.0.0.1:9898` accepts connections only from inside the pod. A loopback listener explains a refused connection from every other pod.

Without `-l`, `ss -tn` lists the connected sockets and their states. Run it in the client pod while a request hangs. A socket that stays in `SYN-SENT` means the client sent the first packet of the TCP handshake and got no answer, which is the socket-level view of a timeout. A count of sockets in `TIME-WAIT` is normal after many short requests.

```sh
kubectl -n starfleet exec shuttle -c netshoot -- ss -tn
```

## Addresses and routes

`ip addr` shows the interfaces and addresses of the namespace, and `ip route` shows its routes. A pod normally has one interface, `eth0`, with the pod IP, and a default route towards its node. `ip route get <address>` prints the route the kernel picks for one destination, which answers "where does this packet go next":

```sh
kubectl -n starfleet exec shuttle -c netshoot -- ip addr show eth0
kubectl -n starfleet exec shuttle -c netshoot -- ip route
```

A pod has no route for the cluster IP range. A packet to a cluster IP follows the default route out of the pod, and the node rewrites it there. That is why a cluster IP cannot be found on any interface, and why a ping to a cluster IP is not a useful test: kube-proxy writes rules only for the ports of the Service.

On a node, the routes show how the network plugin connects the nodes. Each node has a route for the pod range of every other node. A missing route to the pod range of one node explains a fault where the Service works for pods on some nodes and not on others.

## Packets in the pod and on the node

`tcpdump` captures packets on an interface and prints one line per packet. The option `-n` prints addresses instead of names, so the capture itself causes no DNS traffic. The command below starts a capture of four packets in `shuttle`, sends one request, and waits for the capture to finish:

```sh
kubectl -n starfleet exec shuttle -c netshoot -- sh -c 'tcpdump -ni eth0 -c 4 tcp port 9898 & sleep 2; curl -s -m 5 -o /dev/null http://probe:9898/healthz; wait'
```

Inside the client pod, the packets go to the cluster IP of the Service. The pod does not know which backend pod answers, because the address is rewritten after the packet leaves the pod. Capture the same request on the node, and the packet goes to the IP address of the `probe` pod. kube-proxy's destination NAT (network address translation) rule changed the destination on the node.

```sh
NODE=$(kubectl -n starfleet get pod shuttle -o jsonpath='{.spec.nodeName}')
kubectl -n starfleet debug "node/$NODE" --image=nicolaka/netshoot:v0.17@sha256:7c6d613e96cbd29bc74f2d1d35035eeb2ec5e7b1cfbbc3277bd697bc3db7b40a --profile=netadmin -- sleep 600
```

In the node debug pod, run `tcpdump -ni any -c 4 tcp port 9898` while you send a request from `shuttle` in a second shell. The interface `any` captures on every interface of the node. Delete the node debug pod afterwards, with `kubectl -n starfleet delete` and its `node-debugger-…` name.

The comparison is the evidence. If the first packet (the SYN) leaves the client pod and never shows up on the node, it was dropped between them. If it shows up on the node with the pod IP, the kube-proxy rules worked, and the fault is further on. If the SYN reaches the server pod and no answer comes back, look at the server pod and at NetworkPolicy.

You can now read every layer of a request from the name down to the packet, and see that the destination changes on the node. The question still open is which rule on the node makes that change, and how to read it.

## Common pitfalls

> [!WARNING]
> A tool shows only its own namespace: `ss` on the node does not list the sockets of a pod. A capture on the wrong interface or in the wrong namespace shows nothing and looks like a drop. In a pod, a Service request shows the cluster IP, not the pod IP. Do not ping a cluster IP to test a Service. And check which tools an image has before you rely on it: `busybox` has no `curl`, `dig`, `ss` or `tcpdump`.
