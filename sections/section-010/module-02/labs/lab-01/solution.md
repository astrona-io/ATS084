---
draft: true
exam_objectives:
- Configuring L4 Services
---
# Map Named Ports And Pin A Client: Solution

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-010-02-01)"
```

## Step 1: Read the fault

The Service has no `targetPort`, so it uses the value of `port`.

```sh
kubectl -n starfleet get service probe -o yaml
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe -o yaml
```

## Step 2: Rewrite the ports and the affinity

Replace the whole `ports` list in one JSON patch, and set the affinity fields.

```sh
kubectl -n starfleet patch service probe --type merge -p '{"spec":{"sessionAffinity":"ClientIP","sessionAffinityConfig":{"clientIP":{"timeoutSeconds":600}}}}'
kubectl -n starfleet patch service probe --type json -p '[{"op":"replace","path":"/spec/ports","value":[{"name":"http","port":80,"targetPort":"http"},{"name":"metrics","port":9797,"targetPort":"metrics"}]}]'
```

## Step 3: Create the NodePort Service

```sh
kubectl -n starfleet apply -f - <<'YAML'
apiVersion: v1
kind: Service
metadata:
  name: probe-node
  namespace: starfleet
spec:
  type: NodePort
  externalTrafficPolicy: Local
  selector:
    app: probe
  ports:
  - port: 80
    targetPort: http
YAML
```

## Step 4: Check

```sh
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe.starfleet:80/healthz
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe.starfleet:9797/metrics
```

## Common pitfalls

> [!WARNING]
> A Service with two ports needs a name on each port. The API server rejects an update that leaves one port without a name.

Submit with `astrona submit -c sections/section-010/module-02/labs/lab-01`. When you finish, remove the environment with `astrona destroy ats-084-lab-010-02-01`.
