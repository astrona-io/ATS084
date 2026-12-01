# Pod DNS Records And Hostnames

A Service name hides the pods behind it, and that is usually what a client wants. Some workloads need the opposite. The members of a database cluster must reach one particular peer, a leader election needs stable member names, and a legacy application may expect its own host name to be a full DNS name. For these cases Kubernetes can give a single pod a DNS name of its own.

There are two kinds of pod names. The first kind encodes an address and exists for every pod address. The second kind is a stable name that you ask for with two fields of the pod and a headless Service. Only the second kind survives a restart of the pod, so it is the one that applications rely on.

## Address names for pods

Every pod address has a name of this form:

`<pod-ip-address>.<namespace>.pod.<cluster-domain>`

The dots of the address become dashes. For a pod with the address `10.244.1.7` in `starfleet`, the name is `10-244-1-7.starfleet.pod.cluster.local`, and an `A` query for it returns `10.244.1.7`. An IPv6 address gets an `AAAA` record in the same way.

The default Corefile of a `kind` cluster sets `pods insecure` on the `kubernetes` plugin. In that mode, CoreDNS turns the dashes back into dots and returns the address without checking that a pod has it. The answer is therefore correct for any well-formed address, and it proves nothing about a running pod. Because the name changes with every new pod address, applications rarely use it; it is mostly useful for tools and for certificates that must name a pod address.

## A stable name with hostname and subdomain

A pod has two optional fields that shape its DNS identity. `spec.hostname` sets the host name of the pod; without it, the host name is the pod name from `metadata.name`. `spec.subdomain` names a subdomain inside the namespace. With both fields set, the pod has this fully qualified domain name:

`<hostname>.<subdomain>.<namespace>.svc.<cluster-domain>`

The fields alone do not create a DNS record. CoreDNS answers the name only when a headless Service with the same name as the subdomain exists in the same namespace and lists the pod as a ready endpoint. The headless Service is the source of the record, and the two fields only choose the name of the pod inside it.

Try it with the headless Service `probe-pods` that selects `app: probe`. Save this as `pod-beacon.yaml`:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: beacon
  namespace: starfleet
  labels:
    app: probe
spec:
  hostname: beacon
  subdomain: probe-pods
  containers:
  - name: probe
    image: ghcr.io/stefanprodan/podinfo:6.15.0
    ports:
    - name: http
      containerPort: 9898
    readinessProbe:
      httpGet:
        path: /readyz
        port: 9898
```

The pod carries the label `app: probe`, so the Service selects it. Apply the file, wait for the pod to become ready and call its own name:

```sh
kubectl apply -f pod-beacon.yaml
kubectl -n starfleet wait --for=condition=Ready pod/beacon --timeout=180s
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://beacon.probe-pods.starfleet.svc.cluster.local:9898/healthz
```

The last command prints `200`. The name reaches `beacon` and only `beacon`, while `probe-pods` still returns all ready pods, including `beacon`.

![Diagram: how hostname, subdomain and a headless Service form the name of one pod](images/pod-hostname-subdomain.svg)

The pod gives the first two labels of the name, and the headless Service with the matching name makes CoreDNS publish it.

Three rules explain most failures with these names. The pod must be ready, unless the Service sets `publishNotReadyAddresses: true`. A pod that sets `subdomain` but no `hostname` gets no name of its own; it appears only in the answer for the Service. And the Service must have exactly the name of the subdomain, in the namespace of the pod. You also cannot add these fields to a running pod; you delete the pod and create it again.

A StatefulSet, the controller for pods with stable identities, uses the same mechanism. Each pod gets its pod name, such as `db-0`, as its host name, and the `serviceName` of the StatefulSet as its subdomain. With a headless Service of that name, the pods resolve as `db-0.db.<namespace>.svc.<cluster-domain>` and keep that name when they are replaced.

## The host name inside the container

The fields also change what the container sees as its own host name. The kubelet sets the Linux host name of the pod to the value of `hostname`, and it writes the full name into `/etc/hosts` of the container. Read the host name of `beacon`:

```sh
kubectl -n starfleet exec beacon -- hostname
```

The command prints `beacon`, the short name. Some applications want the full name as their host name. For them, set `spec.setHostnameAsFQDN: true`. The kubelet then sets the host name to the fully qualified domain name, and both `hostname` and `hostname --fqdn` inside the container print `beacon.probe-pods.starfleet.svc.cluster.local`. The field has been stable since Kubernetes v1.22.

The Linux kernel limits a host name to 64 characters. If the full name is longer, the kubelet cannot set it, and the pod stays in `Pending` or `ContainerCreating` with error events that name the problem. Long namespace and Service names reach this limit quickly, so check the length before you switch the field on.

## Reverse lookups

CoreDNS also answers reverse queries, which turn an address into a name. They use the zones `in-addr.arpa` for IPv4 and `ip6.arpa` for IPv6, and the answer is a pointer (`PTR`) record. For a cluster IP, the pointer names the Service. For the address of a pod behind a headless Service, it names the pod inside that Service. Tools that write the name of a client into their logs use these lookups.

A single pod can now have a stable name, and you know which object makes that name exist. What is still open is how a client gets from a short name such as `probe-pods` to the full name that CoreDNS answers, and why that sometimes costs several queries.

## Common pitfalls

> [!WARNING]
> `hostname` and `subdomain` do nothing without a headless Service whose name equals the subdomain in the same namespace, and the pod must be selected by that Service and ready. A pod with only `subdomain` gets no name of its own. An address name such as `10-244-1-7.starfleet.pod.cluster.local` resolves even when no pod has that address. With `setHostnameAsFQDN: true`, a full name longer than 64 characters keeps the pod from starting.
