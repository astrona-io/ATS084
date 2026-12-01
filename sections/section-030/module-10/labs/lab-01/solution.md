---
draft: true
exam_objectives:
- Customizing coreDNS for Services
---
# Publish Headless And Alias Records: Solution

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-030-01-01)"
```

## Step 1: Create the headless Service

A headless Service sets `clusterIP: None`.

```sh
kubectl -n starfleet apply -f - <<'YAML'
apiVersion: v1
kind: Service
metadata:
  name: probe-pods
  namespace: starfleet
spec:
  clusterIP: None
  selector:
    app: probe
  ports:
  - port: 9898
    targetPort: 9898
YAML
```

## Step 2: Create the alias

```sh
kubectl -n outpost apply -f - <<'YAML'
apiVersion: v1
kind: Service
metadata:
  name: probe-alias
  namespace: outpost
spec:
  type: ExternalName
  externalName: probe.starfleet.svc.cluster.local
YAML
kubectl -n outpost exec drifter -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe-alias:9898/healthz
```

The call prints `200` when the alias resolves to the Service.

## Step 3: Read the DNS facts and save them

```sh
kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' | grep -E '^[[:space:]]*kubernetes '
kubectl -n starfleet exec shuttle -- cat /etc/resolv.conf
kubectl -n kube-system get service kube-dns -o jsonpath='{.spec.clusterIP}'

kubectl -n starfleet create configmap dns-report \
  --from-literal=cluster-domain="$(kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' | grep -E '^[[:space:]]*kubernetes ' | awk '{print $2; exit}')" \
  --from-literal=first-search="$(kubectl -n starfleet exec shuttle -- cat /etc/resolv.conf | awk '/^search/{print $2; exit}')" \
  --from-literal=kube-dns-ip="$(kubectl -n kube-system get service kube-dns -o jsonpath='{.spec.clusterIP}')"
```

## Common pitfalls

> [!WARNING]
> The cluster domain is the second word of the `kubernetes` line, not the whole line. The first search entry is the name that starts with `starfleet`, and it does not include the word `search`.

Submit with `astrona submit -c sections/section-030/module-10/labs/lab-01`. When you finish, remove the environment with `astrona destroy ats-084-lab-030-01-01`.
