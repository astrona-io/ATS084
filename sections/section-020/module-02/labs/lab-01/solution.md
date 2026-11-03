---
draft: true
exam_objectives:
- Understanding kube-proxy and CNI Alternatives
---
# Verify Services Without kube-proxy: Solution

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-020-02-01)"
```

## Step 1: Create the NodePort Service

```sh
kubectl -n starfleet apply -f - <<'YAML'
apiVersion: v1
kind: Service
metadata:
  name: probe-node
  namespace: starfleet
spec:
  type: NodePort
  selector:
    app: probe
  ports:
  - port: 9898
    targetPort: 9898
    nodePort: 30081
YAML
```

## Step 2: Check the Services

```sh
NODE_IP=$(kubectl get nodes -o jsonpath='{.items[0].status.addresses[?(@.type=="InternalIP")].address}')
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe.starfleet:9898/healthz
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://$NODE_IP:30081/healthz
```

## Step 3: Write the report

```sh
kubectl -n starfleet create configmap datapath-report \
  --from-literal=kube-proxy-pods="$(kubectl -n kube-system get pods -l k8s-app=kube-proxy --no-headers | wc -l | tr -d ' ')" \
  --from-literal=cilium-agents-ready="$(kubectl -n kube-system get daemonset cilium -o jsonpath='{.status.numberReady}')" \
  --from-literal=probe-cluster-ip="$(kubectl -n starfleet get service probe -o jsonpath='{.spec.clusterIP}')"
```

## Common pitfalls

> [!WARNING]
> A count of zero is a valid value, so write `0` and do not leave the key out. Also use the internal address of a node, not `localhost`, because the request starts inside a Pod.

Submit with `astrona submit -c sections/section-020/module-02/labs/lab-01`. When you finish, remove the environment with `astrona destroy ats-084-lab-020-02-01`.
