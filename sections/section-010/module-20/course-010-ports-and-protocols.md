# Ports And Protocols

Most Service faults are port faults. The Service exists, the pods are ready, and the connection still fails, because the Service sends traffic to a port where nothing listens. This part defines every port field of a Service, shows how named ports prevent a common fault, and explains how protocols and Services with several ports work.

## The three port fields

Each entry in `spec.ports` can set three numbers. `port` is the port on the cluster IP: clients connect to `<cluster IP>:<port>`. `targetPort` is the port on the pod where the container listens. `nodePort` is the port that kube-proxy opens on every node, for the NodePort and LoadBalancer types.

If you leave out `targetPort`, the API server sets it to the value of `port`. This default hides a fault when the two differ. A Service with `port: 80` and no `targetPort` sends traffic to port 80 of the pod, and a container that listens on 9898 never receives it.

```yaml
spec:
  selector:
    app: probe
  ports:
  - port: 80
    targetPort: 9898
```

This Service accepts connections on port 80 and forwards them to port 9898 of the pods. kube-proxy rewrites the port as well as the address, so the container never sees port 80.

![Diagram: a client connects to the cluster IP on port 80, kube-proxy rewrites it to the pod address on the container port named http, 9898](images/port-mapping.svg)

The drawing shows which port each side sees and which component changes it.

## Named ports

`targetPort` can be a name instead of a number. The name refers to the `name` of a port that the container declares. The EndpointSlice controller looks up the name in each pod, so different pods behind one Service can use different numbers for the same name. This helps during a migration, when old pods listen on 8080 and new pods listen on 9898.

```yaml
# In the pod template
ports:
- name: http
  containerPort: 9898
# In the Service
ports:
- port: 80
  targetPort: http
```

The EndpointSlice stores the number that the controller found. If a pod does not declare the named port, the controller leaves that pod out of the slice for that port. A typing error in the name therefore gives an empty slice, not a clear error message.

## Services with several ports

A Service can expose several ports. When you list more than one port, every entry needs a `name`. The name must be a lowercase DNS label, and the names inside one Service must be unique. The cluster DNS also uses the names in its SRV records, which tell a client the port number for a named service.

Save this as `service-probe-multi.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe-multi
  namespace: starfleet
spec:
  selector:
    app: probe
  ports:
  - name: http
    port: 80
    targetPort: http
  - name: metrics
    port: 9797
    targetPort: metrics
```

Apply it:

```sh
kubectl apply -f service-probe-multi.yaml
```

Then check the result. The slice lists one `ports` entry for each name, with the container port number that the controller found:

```sh
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe-multi -o jsonpath='{.items[*].ports}{"\n"}'
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe-multi:80/healthz
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe-multi:9797/metrics
```

A `200` from each `curl` command shows that both ports reach the right container ports. Each port gets its own kube-proxy rule, but all ports share the same cluster IP and the same endpoints. One port cannot choose different pods from another.

## Protocols

The `protocol` field accepts `TCP`, `UDP` and `SCTP`. The default is TCP. Stream Control Transmission Protocol (SCTP) needs support from the kernel and the network plugin. A single Service port has one protocol, so to expose one number over TCP and UDP, as DNS does on port 53, you list two entries with different names.

```yaml
ports:
- name: dns-udp
  port: 53
  protocol: UDP
- name: dns-tcp
  port: 53
  protocol: TCP
```

`appProtocol` is a different field. It names the application-layer protocol of the port, such as `http`, `https` or `kubernetes.io/h2c`. Kubernetes does not act on it. An implementation such as a Gateway controller can read it to choose the right behaviour for that port.

## A checklist for port faults

Read the container `ports` of the pod, then `targetPort` and `port` of the Service, then the `ports` of the EndpointSlice. The slice shows what the controller resolved, so it is the best single source. If the slice has the wrong number, fix the Service. If the number is right and the connection still fails, call the pod directly on its address and port, which tells you whether the application listens at all.

You now know how a connection is addressed, from the Service port to the container port. The remaining question is which endpoint takes the connection, and whether a Service may restrict that choice.

## Common pitfalls

> [!WARNING]
> A missing `targetPort` equals `port`. When the Service port is 80 and the container listens on 9898, the Service has endpoints, but every connection fails.
>
> A named `targetPort` is matched against the container port names of each pod. A typing error silently removes the pods from the slice.
>
> A Service with more than one port needs a unique `name` on every port, or the API server rejects it.
