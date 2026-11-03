---
draft: true
exam_objectives:
- Understanding kube-proxy and CNI Alternatives
---
# kube-proxy And Cilium Capstone: Solution

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-020-cap)"
```

## Step 1: Repair probe

```sh
kubectl -n starfleet patch service probe --type json -p '[{"op":"replace","path":"/spec/selector","value":{"app":"probe"}},{"op":"replace","path":"/spec/ports","value":[{"name":"http","port":80,"targetPort":"http"}]}]'
```

## Step 2: Create the NodePort Service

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
    nodePort: 30082
YAML
```

## Step 3: Write the report

```sh
kubectl -n starfleet create configmap datapath-report \
  --from-literal=kube-proxy-pods="$(kubectl -n kube-system get pods -l k8s-app=kube-proxy --no-headers | wc -l | tr -d ' ')" \
  --from-literal=cilium-agents-ready="$(kubectl -n kube-system get daemonset cilium -o jsonpath='{.status.numberReady}')" \
  --from-literal=probe-cluster-ip="$(kubectl -n starfleet get service probe -o jsonpath='{.spec.clusterIP}')" \
  --from-literal=probe-endpoints="$(kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe -o jsonpath='{range .items[*].endpoints[?(@.conditions.ready==true)]}{.addresses[0]}{"\n"}{end}' | grep -c .)"
```

## Common pitfalls

> [!WARNING]
> Write the report after the repair, so the endpoint count is the final one. A count of zero kube-proxy Pods is correct on this cluster.

Submit with `astrona submit -c sections/section-020/capstone/labs/lab-01`. When you finish, remove the environment with `astrona destroy ats-084-lab-020-cap`.
