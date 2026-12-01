# Find A Loopback Listener And A Wrong Protocol — Solution

You solve this lab by walking each Service through the same order of checks: the Service, its EndpointSlice, the pods behind it, and the port and protocol that carry the traffic. Keep `astrona submit --watch` running in a second terminal: it grades the lab again and again while you work and records nothing. Each check below turns green as you finish its task.

## Step 1: look at the starting state

Reproduce the failure from `drifter`, then read the Services, their EndpointSlices and the pods:

```sh
for service in inventory returns; do
  kubectl -n outpost-084-040-01-02 exec drifter -- curl -s -m 5 -o /dev/null -w "$service %{http_code}\n" "http://$service.starfleet-084-040-01-02.svc.cluster.local:9898/healthz"
done
kubectl -n starfleet-084-040-01-02 get services -o wide
kubectl -n starfleet-084-040-01-02 get endpointslices
kubectl -n starfleet-084-040-01-02 get pods -o wide
```

No request gets an HTTP response. The two Services fail in two different places. The `inventory` pod is `Running` but not ready, and `returns` has a ready endpoint on port 9898.

## Step 2: fix the listen address of inventory (check `inventory-fixed`)

The `inventory` pod is not ready, so its EndpointSlice marks the endpoint `ready: false`. The probe path `/readyz` is correct, so read the events to see why the kubelet's probe fails:

```sh
kubectl -n starfleet-084-040-01-02 describe pod -l app=inventory
```

The kubelet sends the probe to the pod IP on port 9898, and the events show that the connection is refused. Look at the listening sockets from an ephemeral debug container, which shares the network namespace of the pod. If the `exec` says the container is not running yet, wait a few seconds and run it again:

```sh
POD=$(kubectl -n starfleet-084-040-01-02 get pod -l app=inventory -o jsonpath='{.items[0].metadata.name}')
kubectl -n starfleet-084-040-01-02 debug "$POD" --image=busybox:1.36.1 --target=inventory -c netcheck -- sleep 600
kubectl -n starfleet-084-040-01-02 exec "$POD" -c netcheck -- netstat -tln
```

The socket on port 9898 has the local address `127.0.0.1`, because the container starts podinfo with `--host=127.0.0.1`. A socket on the loopback address only accepts connections from inside the pod, so the kubelet probe and every client fail. Remove the flag so podinfo listens on all addresses. Save this as `deployment-inventory.yaml`:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: inventory
  namespace: starfleet-084-040-01-02
spec:
  replicas: 1
  selector:
    matchLabels:
      app: inventory
  template:
    metadata:
      labels:
        app: inventory
    spec:
      containers:
      - name: inventory
        image: ghcr.io/stefanprodan/podinfo:6.15.0
        command:
        - ./podinfo
        - --port=9898
        ports:
        - containerPort: 9898
        readinessProbe:
          httpGet:
            path: /readyz
            port: 9898
```

Apply it and wait for the rollout:

```sh
kubectl apply -f deployment-inventory.yaml
kubectl -n starfleet-084-040-01-02 rollout status deployment/inventory --timeout=180s
```

## Step 3: fix the protocol of returns (check `returns-fixed`)

The Service `returns` has a ready endpoint, so the selector, the pod and the probe are fine. Its port uses `protocol: UDP`. kube-proxy writes rules only for UDP traffic to that cluster IP and port, so a TCP connection from `curl` matches no rule and gets no answer until it times out. podinfo serves HTTP over TCP. Save this as `service-returns.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: returns
  namespace: starfleet-084-040-01-02
spec:
  selector:
    app: returns
  ports:
  - port: 9898
    protocol: TCP
    targetPort: 9898
```

Apply it:

```sh
kubectl apply -f service-returns.yaml
```

## Step 4: write the fault report (check `fault-report`)

Name the original cause of each Service with the words the task allows. A wrong `targetPort` would leave the EndpointSlice without a port, and a wrong selector would leave it empty; neither happened here. Save this as `configmap-fault-report.yaml`:

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: fault-report
  namespace: starfleet-084-040-01-02
data:
  inventory-cause: listen-address
  returns-cause: protocol
```

Apply it:

```sh
kubectl apply -f configmap-fault-report.yaml
```

## Step 5: test from drifter

Run the same requests as in the first step:

```sh
for service in inventory returns; do
  kubectl -n outpost-084-040-01-02 exec drifter -- curl -s -m 5 -o /dev/null -w "$service %{http_code}\n" "http://$service.starfleet-084-040-01-02.svc.cluster.local:9898/healthz"
done
```

Each line must end in `200`.

## Step 6: submit

When `astrona submit --watch` shows every check passing, stop it and run `astrona submit`. This grades the lab for real, ends the attempt and removes the lab.

## Common pitfalls

> [!WARNING]
> Do not call the `inventory` fault `readiness`. The probe is correct; it fails because the application listens only on the loopback address.
>
> Do not remove the readiness probe of `inventory` or change its path. The grader requires the HTTP probe on port 9898, and a pod that listens on `127.0.0.1` still receives no traffic through the Service.
>
> Do not call the `returns` fault `target-port`. The EndpointSlice of `returns` lists a ready endpoint on port 9898; only the protocol is wrong.
