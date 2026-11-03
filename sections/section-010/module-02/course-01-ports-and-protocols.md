---
draft: true
exam_objectives:
- Configuring L4 Services
---
# Ports And Protocols

Most Service faults are port faults. The Service exists, the Pods are ready, and the connection still fails because the Service sends traffic to a port where nothing listens. This part defines every port field of a Service, shows how named ports remove a common source of drift, and explains how protocols and multi-port Services work.

## The three port fields

Each entry in `spec.ports` can set three numbers. `port` is the port on the cluster IP: clients connect to `<cluster IP>:<port>`. `targetPort` is the port on the Pod where the container listens. `nodePort` is the port on every node for the NodePort and LoadBalancer types.

If you omit `targetPort`, Kubernetes uses the value of `port`. This default hides a fault when the two differ. A Service with `port: 80` and no `targetPort` sends traffic to port 80 of the Pod, and a container that listens on 8080 never receives it.

```yaml
spec:
  selector:
    app: probe
  ports:
  - port: 80
    targetPort: 9898
```

This Service accepts connections on port 80 and forwards them to port 9898 of the Pods. The destination translation changes the port as well as the address, so the container never sees port 80.

## Named ports

`targetPort` can be a name instead of a number. The name refers to a `name` that the container declares in `ports`. Kubernetes resolves the name for each Pod, so different Pods behind one Service can use different numbers for the same name. This helps during a migration, when old Pods listen on 8080 and new Pods listen on 9898.

```yaml
# In the Pod template
ports:
- name: http
  containerPort: 9898
# In the Service
ports:
- port: 80
  targetPort: http
```

The EndpointSlice then stores the resolved number for each endpoint. If a Pod does not declare the named port, the Pod is not added to the slice for that port. A typing error in the name therefore gives an empty slice and not a clear error.

## Multi-port Services

A Service can expose several ports. When you list more than one port, every entry must have a `name`. The name must be a lowercase DNS label, and the names inside one Service must be unique. The names also become part of SRV records in the cluster DNS.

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
    port: 9898
    targetPort: http
  - name: metrics
    port: 9797
    targetPort: metrics
```

Each port has its own rule on the node, and all ports share the same cluster IP and the same endpoints. The ports cannot choose different Pods.

## Protocols

The `protocol` field accepts `TCP`, `UDP` and `SCTP`. The default is TCP. Stream Control Transmission Protocol (SCTP) needs support from the kernel and the network plugin. A single Service port has one protocol. To expose the same number over TCP and UDP, which DNS does on port 53, you list two entries with different names.

```yaml
ports:
- name: dns-udp
  port: 53
  protocol: UDP
- name: dns-tcp
  port: 53
  protocol: TCP
```

`appProtocol` is a different field. It is a hint about the application layer protocol, such as `http`, `https` or `kubernetes.io/h2c`. Kubernetes does not enforce it. An implementation such as a Gateway controller can read it to choose the right behaviour for that port.

## Try it

Create the multi-port Service from the example and read what the API server stored.

<!-- astrona:playground:renew -->

```sh
kubectl -n starfleet apply -f - <<'YAML'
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
YAML
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe-multi -o yaml
```

The slice lists a `ports` entry for each name and the resolved Pod port number for it. Now call both ports through the Service name.

```sh
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe-multi:80/healthz
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe-multi:9797/metrics
```

A `200` for each call shows that both ports map to the right container ports. Try the Service without a `targetPort` to see the default: remove `targetPort` from the `http` entry and apply it again, and the call to port 80 should fail.

## A checklist for port faults

Read the container `ports` of the Pod, then `targetPort` and `port` of the Service, then the `ports` of the EndpointSlice. The slice shows what the control plane resolved, so it is the best single source. If the slice has the wrong number, fix the Service. If the number is right and the connection still fails, test the Pod directly with its IP address and port. That test tells you whether the application listens at all.

You now know how a connection is addressed. The remaining question is which endpoint takes it, and whether Kubernetes may restrict that choice.

## Common pitfalls

> [!WARNING]
> A missing `targetPort` equals `port`. When a Service port is 80 and the container listens on 9898, the Service has endpoints but every connection fails. Also, a named `targetPort` is matched against the container port name in each Pod, so a typing error removes the Pod from the slice silently.
