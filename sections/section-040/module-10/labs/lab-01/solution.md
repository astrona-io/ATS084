# Find And Fix Three Service Faults — Solution

You solve this lab by reading each Service in a fixed order (Service, EndpointSlice, pods, ports) and changing only the object that is wrong. Keep `astrona submit --watch` running in a second terminal: it grades the lab again and again while you work and records nothing. Each check below turns green as you finish its task.

## Step 1: look at the starting state

Reproduce the failure from the client the task names, then read the Services, their EndpointSlices and the pods:

```sh
for service in orders billing catalog; do
  kubectl -n outpost-084-040-01-01 exec drifter -- curl -s -m 5 -o /dev/null -w "$service %{http_code}\n" "http://$service.starfleet-084-040-01-01.svc.cluster.local:9898/healthz"
done
kubectl -n starfleet-084-040-01-01 get services -o wide
kubectl -n starfleet-084-040-01-01 get endpointslices
kubectl -n starfleet-084-040-01-01 get pods --show-labels
```

Every request prints `000`, which means `curl` got no HTTP response at all. All three Services exist, so CoreDNS has a record for each name and the fault sits further along the path. The `-o wide` output shows the selector of each Service, and the EndpointSlice list shows which Services have endpoints and on which port.

## Step 2: fix the selector of orders (check `orders-fixed`)

The Service `orders` selects `app=order`, but the pods carry `app=orders`. The EndpointSlice controller finds no pod with that label, so the slice for `orders` has no endpoints. kube-proxy then has nowhere to send the traffic for the cluster IP and rejects the connection.

Fix the Service, not the pods: the pod labels must keep matching the selector of the Deployment. Save this as `service-orders.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: orders
  namespace: starfleet-084-040-01-01
spec:
  selector:
    app: orders
  ports:
  - port: 9898
    targetPort: 9898
```

Apply it:

```sh
kubectl apply -f service-orders.yaml
```

Then check the result. The slice now lists the address of the `orders` pod:

```sh
kubectl -n starfleet-084-040-01-01 get endpointslices -l kubernetes.io/service-name=orders
```

## Step 3: fix the target port of billing (check `billing-fixed`)

The Service `billing` selects the right pods, and its EndpointSlice has a ready endpoint. The slice lists port 9999, because the Service has `targetPort: 9999`. The podinfo container listens on 9898, so the pod answers a connection on 9999 with a reset.

Save this as `service-billing.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: billing
  namespace: starfleet-084-040-01-01
spec:
  selector:
    app: billing
  ports:
  - port: 9898
    targetPort: 9898
```

Apply it:

```sh
kubectl apply -f service-billing.yaml
```

The EndpointSlice now lists port 9898 for the same pod address.

## Step 4: fix the readiness probe of catalog (check `catalog-fixed`)

The Service `catalog` selects the right pod, but the pod is `Running` and not `Ready`. The kubelet runs the readiness probe and gets an error status for `/not-a-real-path`, so the EndpointSlice marks the endpoint `ready: false` and kube-proxy does not use it. The events show the failing probe:

```sh
kubectl -n starfleet-084-040-01-01 describe pod -l app=catalog
```

podinfo answers its readiness check on `/readyz`. Repair the probe path and keep the probe. Save this as `deployment-catalog.yaml`:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: catalog
  namespace: starfleet-084-040-01-01
spec:
  replicas: 1
  selector:
    matchLabels:
      app: catalog
  template:
    metadata:
      labels:
        app: catalog
    spec:
      containers:
      - name: catalog
        image: ghcr.io/stefanprodan/podinfo:6.15.0
        ports:
        - containerPort: 9898
        readinessProbe:
          httpGet:
            path: /readyz
            port: 9898
```

Apply it and wait for the rollout. The change to the pod template makes the Deployment start a new pod:

```sh
kubectl apply -f deployment-catalog.yaml
kubectl -n starfleet-084-040-01-01 rollout status deployment/catalog --timeout=180s
```

## Step 5: write the fault report (check `fault-report`)

Name the original cause of each Service with the words the task allows. Save this as `configmap-fault-report.yaml`:

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: fault-report
  namespace: starfleet-084-040-01-01
data:
  orders-cause: selector
  billing-cause: target-port
  catalog-cause: readiness
```

Apply it:

```sh
kubectl apply -f configmap-fault-report.yaml
```

## Step 6: test from drifter

Run the same requests as in the first step:

```sh
for service in orders billing catalog; do
  kubectl -n outpost-084-040-01-01 exec drifter -- curl -s -m 5 -o /dev/null -w "$service %{http_code}\n" "http://$service.starfleet-084-040-01-01.svc.cluster.local:9898/healthz"
done
```

Each line must end in `200`.

## Step 7: submit

When `astrona submit --watch` shows every check passing, stop it and run `astrona submit`. This grades the lab for real, ends the attempt and removes the lab.

## Common pitfalls

> [!WARNING]
> Do not change the pod labels of `orders` to `app: order`. The selector of a Deployment cannot change, so the new pods would no longer match their own Deployment.
>
> Do not remove the readiness probe of `catalog` to make the pod ready. The grader requires an HTTP readiness probe, and a pod without one receives traffic before it can answer.
>
> Do not fix `billing` by changing the Service port to 9999 or by deleting and recreating the Service. The Service must stay on port 9898 and send traffic to container port 9898.
