# Repair And Expose The Probe Service — Solution

You solve this lab with four Service files. Keep `astrona submit --watch` running in a second terminal: it grades the lab again and again while you work and records nothing. Each check below turns green as you finish its task.

## Step 1: look at the starting state

Compare the selector of the Service with the labels of the pods, and read the EndpointSlice of the Service:

```sh
kubectl -n starfleet-084-010-01-01 get service probe -o jsonpath='{.spec.selector}{"\n"}'
kubectl -n starfleet-084-010-01-01 get pods --show-labels
kubectl -n starfleet-084-010-01-01 get endpointslices -l kubernetes.io/service-name=probe
```

The selector asks for `app: probe-api`, but the pods carry `app: probe`. The API server accepts a selector that matches nothing, so the Service exists with a cluster IP, but the EndpointSlice controller finds no pod and the slice has no address.

## Step 2: repair the selector (check `probe-endpoints`)

Fix the Service, not the pods: the task does not allow a change to the pod labels. Save this as `service-probe.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe
  namespace: starfleet-084-010-01-01
spec:
  selector:
    app: probe
  ports:
  - port: 9898
    targetPort: 9898
```

Apply it:

```sh
kubectl apply -f service-probe.yaml
```

Then check the result. The EndpointSlice controller now adds both pods, and the `ENDPOINTS` column lists two addresses:

```sh
kubectl -n starfleet-084-010-01-01 get endpointslices -l kubernetes.io/service-name=probe
```

## Step 3: create the NodePort Service (check `probe-node`)

A NodePort Service gets a cluster IP and also a port that kube-proxy opens on every node. The node port must lie in the range 30000 to 32767. Save this as `service-probe-node.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe-node
  namespace: starfleet-084-010-01-01
spec:
  type: NodePort
  selector:
    app: probe
  ports:
  - port: 9898
    targetPort: 9898
    nodePort: 30080
```

Apply it:

```sh
kubectl apply -f service-probe-node.yaml
```

## Step 4: create the headless Service (check `probe-direct`)

A headless Service sets `clusterIP: None`. The control plane gives it no virtual IP address and kube-proxy writes no rules for it, but the EndpointSlice controller still lists the pods, and the cluster DNS answers with the pod addresses. Save this as `service-probe-direct.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe-direct
  namespace: starfleet-084-010-01-01
spec:
  clusterIP: None
  selector:
    app: probe
  ports:
  - port: 9898
    targetPort: 9898
```

Apply it:

```sh
kubectl apply -f service-probe-direct.yaml
```

## Step 5: create the ExternalName Service (check `probe-alias`)

An ExternalName Service has no selector and no cluster IP. The cluster DNS answers a lookup of its name with a CNAME record, an alias that points to the name in `spec.externalName`. Use the full name of the Service `probe`. Save this as `service-probe-alias.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe-alias
  namespace: starfleet-084-010-01-01
spec:
  type: ExternalName
  externalName: probe.starfleet-084-010-01-01.svc.cluster.local
```

Apply it:

```sh
kubectl apply -f service-probe-alias.yaml
```

## Step 6: test every Service (all checks)

Read the Services, then send requests from `shuttle`. The address of the worker node comes from the node of one `probe` pod:

```sh
kubectl -n starfleet-084-010-01-01 get services
NODE_NAME=$(kubectl -n starfleet-084-010-01-01 get pods -l app=probe -o jsonpath='{.items[0].spec.nodeName}')
NODE_IP=$(kubectl get node "$NODE_NAME" -o jsonpath='{.status.addresses[?(@.type=="InternalIP")].address}')
kubectl -n starfleet-084-010-01-01 exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe:9898/healthz
kubectl -n starfleet-084-010-01-01 exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' "http://$NODE_IP:30080/healthz"
kubectl -n starfleet-084-010-01-01 exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe-alias:9898/healthz
kubectl -n starfleet-084-010-01-01 get endpointslices -l kubernetes.io/service-name=probe-direct
```

Each `curl` command must print `200`. In the Service list, `probe-direct` shows `None` in the `CLUSTER-IP` column and `probe-alias` shows the DNS name in the `EXTERNAL-IP` column. The last command must list both pod addresses.

## Step 7: submit

When `astrona submit --watch` shows every check passing, stop it and run `astrona submit`. This grades the lab for real, ends the attempt and removes the lab.

## Common pitfalls

> [!WARNING]
> Do not fix the fault by adding the label `app: probe-api` to the pods. The task forbids changes to the pods, and a rollout would remove the label again.
>
> A headless Service needs `clusterIP: None` when you create it. You cannot change the cluster IP of an existing Service to `None`; delete the Service and create it again instead.
>
> `externalName` takes a DNS name, not a URL. Do not add `http://` or a port. Use the full name: the CNAME record contains exactly the text you write, and the short name `probe` is not a full DNS name.
