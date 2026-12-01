# Service Types And The Virtual IP

A client that wants to reach an application needs an address that does not change when pods are replaced. A Service gives that address. The Service type decides how far the address reaches: only inside the cluster, on every node, or outside the cluster through a load balancer.

This part describes each type and what the control plane creates for it. It starts with the default type and the question that confuses many readers: where does a cluster IP actually live?

## The ClusterIP Service

A Service is a Kubernetes API object in a namespace. The default type is `ClusterIP`. When you create the Service, the API server allocates one IP address from the Service range of the cluster. That address is the cluster IP. It stays the same for the whole life of the Service, and it works only inside the cluster.

Your playground already has a ClusterIP Service called `probe`. Read it and the address it received:

```sh
kubectl -n starfleet get service probe -o wide
kubectl -n starfleet get service probe -o jsonpath='{.spec.clusterIP}{"\n"}'
```

The second command prints only the cluster IP. The Service range is set by the flag `--service-cluster-ip-range` of the API server (`kube-apiserver`), and the API server records each allocation, so two Services never get the same cluster IP. The cluster DNS also publishes the name `probe.starfleet.svc.cluster.local` for the Service, so clients can use a name instead of the address.

## A virtual address with no owner

A cluster IP is not assigned to any network interface. No pod, node or device answers an Address Resolution Protocol (ARP) request for it. It is a virtual IP: it exists only as a match in packet rules on every node.

The component that writes those rules is kube-proxy, an agent that runs on each node. It watches Services and EndpointSlices through the API server. For each Service port it writes rules that match packets sent to the cluster IP and port, and it replaces the destination with the address and port of one pod. This replacement is called destination network address translation (DNAT). The Linux kernel's connection tracking table (conntrack) remembers the translation, so the reply packets are translated back.

![Diagram: kube-proxy rules on the client's node rewrite a packet for the cluster IP to the address of one probe pod](images/cluster-ip-dnat.svg)

The drawing shows that the translation happens on the node of the client, before the packet leaves that node.

Call the Service from the `shuttle` pod, once through the cluster IP and once through the name:

```sh
CLUSTER_IP=$(kubectl -n starfleet get service probe -o jsonpath='{.spec.clusterIP}')
kubectl -n starfleet exec shuttle -- curl -s -m 5 "http://$CLUSTER_IP:9898/healthz"
kubectl -n starfleet exec shuttle -- curl -s -m 5 http://probe:9898/healthz
```

Both commands reach the same pods. The first one uses the address directly; the second one asks the cluster DNS for the address first. Because the rules match a protocol and a port, a `ping` to a cluster IP normally gets no answer: the rules match TCP, UDP or SCTP ports, not Internet Control Message Protocol (ICMP) echo requests.

## NodePort and LoadBalancer

A `NodePort` Service is a ClusterIP Service with one more feature. The control plane picks a port from the node port range, which is 30000 to 32767 by default, and kube-proxy opens that port on every node. A connection to any node address on the node port goes to a pod of the Service. You can choose the port yourself with the `nodePort` field, but the value must be in the range and unused.

Create a NodePort Service for the `probe` pods and read the port that the control plane chose:

```sh
kubectl -n starfleet expose deployment probe --name=probe-node --type=NodePort --port=9898
kubectl -n starfleet get service probe-node
```

The `PORT(S)` column shows the Service port, a colon, and then the node port.

A `LoadBalancer` Service is a NodePort Service plus a request for an external load balancer. A controller outside the core of Kubernetes, such as the cloud controller manager of a cloud provider, creates the load balancer and writes its address into `status.loadBalancer.ingress`. On a cluster without such a controller, such as kind, the `EXTERNAL-IP` column stays `<pending>`, and the Service still works as a NodePort Service.

### loadBalancerClass

A cluster can run more than one load balancer controller. The field `spec.loadBalancerClass` names the controller that must handle a Service, as a label-style string such as `example.com/internal-vip`. The field is valid only on `type: LoadBalancer`, and you cannot change it after you set it. The default load balancer of the cloud provider ignores every Service that sets the field, and only a controller that watches for that class creates a load balancer.

```yaml
spec:
  type: LoadBalancer
  loadBalancerClass: example.com/internal-vip
```

When no controller handles the class, the Service stays `<pending>` forever. Kubernetes does not report an error, because it cannot know that a controller is missing.

### externalIPs

The field `spec.externalIPs` lists addresses that kube-proxy accepts for the Service in addition to the cluster IP. When a packet for one of those addresses and the Service port reaches a node, kube-proxy sends it to a pod of the Service. Kubernetes does not allocate or announce these addresses. The cluster administrator must route them to a node.

```yaml
spec:
  selector:
    app: probe
  ports:
  - port: 9898
  externalIPs:
  - 198.51.100.32
```

The address `198.51.100.32` is from a documentation range and stands for a real address of your network. Any user who can create a Service can claim any address this way and capture its traffic inside the cluster. For that reason many clusters turn on the `DenyServiceExternalIPs` admission plugin of the API server, which rejects the field. Kubernetes v1.36 deprecated `externalIPs`; v1.37, the version of the playground, still accepts it.

## ExternalName and headless Services

An `ExternalName` Service has no selector, no cluster IP and no kube-proxy rules. It makes the cluster DNS answer with a Canonical Name (CNAME) record, an alias that points to the name in `spec.externalName`. The client then looks up that name itself. Because it is only a DNS answer, the Service does not change ports, and `externalName` must be a DNS name, not an IP address. Save this as `service-probe-alias.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe-alias
  namespace: starfleet
spec:
  type: ExternalName
  externalName: probe.starfleet.svc.cluster.local
```

Apply it:

```sh
kubectl apply -f service-probe-alias.yaml
```

Then check the result. The `drifter` pod in `outpost` reaches the `probe` pods through the alias:

```sh
kubectl -n outpost exec drifter -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe-alias.starfleet:9898/healthz
```

A headless Service is not a separate type. It is a Service with `clusterIP: None`. The API server allocates no virtual IP, and kube-proxy writes no rules for it. The cluster DNS answers a lookup of the name with the addresses of the ready pods, so the client picks a pod itself. StatefulSets use a headless Service to give each pod its own DNS name.

![Diagram: what each Service type adds on top of the type below it, from ExternalName and headless to LoadBalancer](images/service-types.svg)

The drawing shows that the types build on each other: a LoadBalancer Service also has a node port, and a NodePort Service also has a cluster IP.

## Choosing a type

Use ClusterIP for traffic between workloads in the cluster. Use NodePort when a client outside the cluster can reach the nodes and you have no load balancer. Use LoadBalancer when a controller can create an external load balancer, and set `loadBalancerClass` when you must choose between several controllers. Use ExternalName to give a stable cluster name to a service outside the cluster. Use a headless Service when the client must see every pod address.

You now know what each type creates and that a cluster IP is only a match in kube-proxy rules. The open question is how the control plane decides which pods stand behind the address, and the selector and the EndpointSlice answer it.

## Common pitfalls

> [!WARNING]
> Do not expect `ping` to work against a cluster IP. The rules match a protocol and a port, so test with `curl` or another TCP or UDP client.
>
> A node port is open on every node, including nodes that run none of the pods. Firewall rules must allow it on all nodes.
>
> You cannot change the cluster IP of an existing Service to `None`. Delete the Service and create it again as a headless Service.
>
> A Service with a `loadBalancerClass` that no controller handles stays `<pending>` with no error.
