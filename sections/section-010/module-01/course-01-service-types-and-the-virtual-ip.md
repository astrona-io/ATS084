---
draft: true
exam_objectives:
- Configuring L4 Services
---
# Service Types And The Virtual IP

A client that wants to reach an application needs an address that does not change when Pods are replaced. A Service gives that address, and the Service type decides how far the address reaches: inside the cluster, on every node, or outside the cluster. This part describes each type and then explains what a cluster IP address really is.

## The ClusterIP Service

A Service is a Kubernetes API object in a namespace. The default type is `ClusterIP`. When you create it, the control plane allocates one IP address from the Service range of the cluster. That address is the cluster IP. It stays the same for the whole life of the Service, and it works only inside the cluster.

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe
  namespace: starfleet
spec:
  type: ClusterIP
  selector:
    app: probe
  ports:
  - port: 9898
    targetPort: 9898
```

The Service range is set by the flag `--service-cluster-ip-range` of the kube-apiserver. The API server stores each allocation, so two Services never receive the same cluster IP. The cluster DNS also publishes the name `probe.starfleet.svc.cluster.local` for the Service, so clients can use a name instead of the address.

## A virtual address with no owner

A cluster IP is not assigned to any network interface. No Pod, node or device answers an Address Resolution Protocol (ARP) request for it. It is a virtual IP, and it exists only as a match in packet-rewriting rules on every node.

A component on each node, normally kube-proxy, watches Services and EndpointSlices through the API server. It writes rules that match packets whose destination is the cluster IP and port. The rule replaces the destination with the address and port of one Pod. This replacement is called destination network address translation (DNAT). The reply packets travel back through the same translation, which the kernel connection tracking table (conntrack) remembers.

```mermaid
flowchart LR
    C["Client Pod"] -->|"to 10.96.x.x:9898"| R["Rules on the client node"]
    R -->|"DNAT to a Pod IP:9898"| P1["probe Pod 1"]
    R -->|"DNAT to a Pod IP:9898"| P2["probe Pod 2"]
```

The translation happens on the node of the client, before the packet leaves the node. This is why the cluster IP does not need to be routable and why a `ping` to a cluster IP normally gets no answer: the rules match TCP, UDP or SCTP ports, and not Internet Control Message Protocol (ICMP) echo requests.

## Try it

Read the Service and the address it received.

<!-- astrona:playground:renew -->

```sh
kubectl -n starfleet get service probe -o wide
kubectl -n starfleet get service probe -o jsonpath='{.spec.clusterIP}{"\n"}'
```

The second command prints only the cluster IP. Call the Service from the `shuttle` Pod through its cluster IP and through its name.

```sh
CLUSTER_IP=$(kubectl -n starfleet get service probe -o jsonpath='{.spec.clusterIP}')
kubectl -n starfleet exec shuttle -- curl -s -m 5 http://$CLUSTER_IP:9898/healthz
kubectl -n starfleet exec shuttle -- curl -s -m 5 http://probe:9898/healthz
```

Both commands reach the same Pods. The first uses the address directly, and the second asks the cluster DNS for the address first.

## NodePort and LoadBalancer

A `NodePort` Service is a ClusterIP Service plus one more feature. The control plane picks a port from the node port range, which is 30000 to 32767 by default, and every node listens on that port. A connection to any node IP on the node port is translated to a Pod of the Service. You can set the port yourself with `nodePort`, but the value must be inside the range and unused.

A `LoadBalancer` Service is a NodePort Service plus a request to the cloud provider. A controller outside Kubernetes, such as the cloud controller manager, creates an external load balancer and writes its address into `status.loadBalancer.ingress`. On a cluster without such a controller, such as kind, the address stays `<pending>` and the Service still works as a NodePort Service.

```sh
kubectl -n starfleet expose deployment probe --name=probe-node --type=NodePort --port=9898
kubectl -n starfleet get service probe-node
```

The `PORT(S)` column shows the Service port, then a colon, then the node port that the control plane chose.

## ExternalName and headless Services

An `ExternalName` Service has no selector, no cluster IP and no proxy rules. It makes the cluster DNS answer with a Canonical Name (CNAME) record that points to the name in `spec.externalName`. The client then resolves that name itself. Because it is only a DNS answer, it does not rewrite ports and it does not work for an IP address as the target.

A headless Service sets `clusterIP: None`. The control plane allocates no virtual IP, and no node writes rules for it. The cluster DNS answers a query for the name with the addresses of the ready Pods, so the client chooses a Pod itself. StatefulSets use this to give each Pod its own DNS name.

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe-direct
  namespace: starfleet
spec:
  clusterIP: None
  selector:
    app: probe
  ports:
  - port: 9898
```

## Choosing a type

Use ClusterIP for traffic between workloads in the cluster. Use NodePort when a client outside the cluster can reach the nodes and you do not have a load balancer. Use LoadBalancer when the platform can create an external load balancer. Use ExternalName to give a stable in-cluster name to an outside service. Use a headless Service when the client must see every Pod address.

The types build on each other: a LoadBalancer Service also has a node port, and a node port Service also has a cluster IP. This means that a single Service of type LoadBalancer is reachable in three ways. The next question is how the control plane decides which Pods stand behind the address, and the selector and the EndpointSlice answer it.

## Common pitfalls

> [!WARNING]
> Do not expect `ping` to work against a cluster IP. The rules match a protocol and a port, so test with `curl` or another client that uses TCP or UDP. Also, a node port is open on every node, including nodes that run none of the Pods, so firewall rules must allow it on all nodes.
