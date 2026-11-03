---
draft: true
exam_objectives:
- Customizing coreDNS for Services
---
# CoreDNS Capstone: Solution

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-030-cap)"
```

## Step 1: Repair the two Services

```sh
kubectl -n starfleet delete service probe-pods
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
kubectl -n outpost patch service probe-alias --type merge -p '{"spec":{"externalName":"probe.starfleet.svc.cluster.local"}}'
```

## Step 2: Add the rewrite rule

```sh
work="$(mktemp -d)"
kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' > "$work/Corefile"
awk '{print} $1=="ready" && !d {print "    rewrite name exact status.lab.test probe.starfleet.svc.cluster.local"; d=1}' "$work/Corefile" > "$work/Corefile.new"
kubectl -n kube-system create configmap coredns --from-file=Corefile="$work/Corefile.new" --dry-run=client -o yaml | kubectl apply -f -
```

## Step 3: Create the tuned Pod

```sh
kubectl -n starfleet apply -f - <<'YAML'
apiVersion: v1
kind: Pod
metadata:
  name: tuned
  namespace: starfleet
spec:
  dnsConfig:
    options:
    - name: ndots
      value: "1"
  containers:
  - name: client
    image: curlimages/curl:8.22.0
    command: ["sh", "-c", "while true; do sleep 30; done"]
YAML
kubectl -n starfleet wait --for=condition=Ready pod/tuned --timeout=120s
```

## Step 4: Write the report

```sh
kubectl -n starfleet create configmap dns-report \
  --from-literal=cluster-domain="$(kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' | grep -E '^[[:space:]]*kubernetes ' | awk '{print $2; exit}')" \
  --from-literal=kube-dns-ip="$(kubectl -n kube-system get service kube-dns -o jsonpath='{.spec.clusterIP}')" \
  --from-literal=headless-addresses="$(kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe-pods -o jsonpath='{range .items[*].endpoints[?(@.conditions.ready==true)]}{.addresses[0]}{"\n"}{end}' | grep -c .)"
```

## Common pitfalls

> [!WARNING]
> The Service `probe-pods` must be deleted and created again, because a cluster IP is immutable. Write the report after the repair so the address count is final.

Submit with `astrona submit -c sections/section-030/capstone/labs/lab-01`. When you finish, remove the environment with `astrona destroy ats-084-lab-030-cap`.
