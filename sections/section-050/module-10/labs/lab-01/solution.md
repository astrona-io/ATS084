# Add Probes To A Deployment — Solution

You solve this lab with one new version of the Deployment `web` and one new Service. Keep `astrona submit --watch` running in a second terminal: it grades the lab again and again while you work and records nothing. Each check below turns green as you finish its task.

## Step 1: look at the starting state

Read the Deployment, its pods and the endpoints of the Service `web`:

```sh
kubectl -n starfleet-084-050-01-01 get deployment web -o yaml
kubectl -n starfleet-084-050-01-01 get pods -l app=web -o wide
kubectl -n starfleet-084-050-01-01 get endpointslices -l kubernetes.io/service-name=web -o yaml
```

The container `web` has no `startupProbe`, `livenessProbe` or `readinessProbe`. Without a readiness probe, the kubelet reports the pod as ready as soon as the container runs, so the EndpointSlice controller lists it as a ready endpoint before the application can answer.

## Step 2: add the startup probe (check `startup-probe`)

A startup probe tells the kubelet when the application has finished starting. Until it passes, the kubelet does not run the liveness and readiness probes. With `periodSeconds: 2` and `failureThreshold: 30`, the application has up to 60 seconds to start before the kubelet restarts the container.

All three probes go into the same Deployment, so you write the whole Deployment once. Save this as `deployment-web.yaml`:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
  namespace: starfleet-084-050-01-01
spec:
  replicas: 2
  selector:
    matchLabels:
      app: web
  template:
    metadata:
      labels:
        app: web
    spec:
      containers:
      - name: web
        image: ghcr.io/stefanprodan/podinfo:6.15.0
        ports:
        - containerPort: 9898
        startupProbe:
          httpGet:
            path: /healthz
            port: 9898
          periodSeconds: 2
          failureThreshold: 30
        livenessProbe:
          httpGet:
            path: /healthz
            port: 9898
          periodSeconds: 10
          failureThreshold: 3
        readinessProbe:
          httpGet:
            path: /readyz
            port: 9898
          periodSeconds: 5
          failureThreshold: 2
```

You apply this file in Step 5, after you have read what each probe does.

## Step 3: add the liveness probe (check `liveness-probe`)

The liveness probe in the same file checks `/healthz` every 10 seconds. After 3 failures in a row, about 30 seconds, the kubelet kills the container and starts it again. The liveness check uses `/healthz` because that path only tells whether the process works; it does not depend on anything outside the pod.

## Step 4: add the readiness probe (check `readiness-probe`)

The readiness probe checks `/readyz` every 5 seconds. After 2 failures in a row, the kubelet sets the pod condition `Ready` to `False`, and the EndpointSlice controller marks the endpoint as not ready, so the Service `web` stops sending new connections to it. The container is not restarted.

## Step 5: create the peer Service and roll out (checks `peer-service` and `rolled-out`)

A headless Service has `clusterIP: None`. It gets no virtual IP address; its DNS name returns the pod addresses directly. `publishNotReadyAddresses: true` tells the EndpointSlice controller to list every selected pod, ready or not, so the pods of a clustered application can find each other before any of them is ready.

Save this as `service-web-peers.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: web-peers
  namespace: starfleet-084-050-01-01
spec:
  clusterIP: None
  publishNotReadyAddresses: true
  selector:
    app: web
  ports:
  - port: 9898
    targetPort: 9898
```

Apply both files:

```sh
kubectl apply -f deployment-web.yaml
kubectl apply -f service-web-peers.yaml
```

Then wait for the rollout. The Deployment controller creates new pods from the changed template and removes the old ones:

```sh
kubectl -n starfleet-084-050-01-01 rollout status deployment/web --timeout=180s
```

## Step 6: test the endpoints and the Service

Compare the two Services. Both must list the two `web` pod addresses:

```sh
kubectl -n starfleet-084-050-01-01 get pods -l app=web -o wide
kubectl -n starfleet-084-050-01-01 get endpointslices -l kubernetes.io/service-name=web
kubectl -n starfleet-084-050-01-01 get endpointslices -l kubernetes.io/service-name=web-peers
```

Then send a request through the Service `web`. The command prints the HTTP status code and must print `200`:

```sh
kubectl -n starfleet-084-050-01-01 exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://web:9898/readyz
```

## Step 7: submit

When `astrona submit --watch` shows every check passing, stop it and run `astrona submit`. This grades the lab for real, ends the attempt and removes the lab.

## Common pitfalls

> [!WARNING]
> Do not point the liveness probe at `/readyz`. A pod that is only busy would then be restarted instead of being taken out of the Service for a short time.
>
> Do not set `publishNotReadyAddresses` on the Service `web`. Ordinary clients would then reach pods that are not ready. Only the new headless Service `web-peers` needs it.
>
> Do not stop at `kubectl apply`. The check `rolled-out` needs pods created from the new template, so wait until `kubectl rollout status` reports success.
