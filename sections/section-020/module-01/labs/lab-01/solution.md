---
draft: true
exam_objectives:
- Understanding kube-proxy and CNI Alternatives
---
# Record The kube-proxy State: Solution

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-020-01-01)"
```

## Step 1: Read the kube-proxy values

The mode is a line in the configuration file that the ConfigMap holds.

```sh
kubectl -n kube-system get configmap kube-proxy -o jsonpath='{.data.config\.conf}' | grep -E '^mode:'
kubectl -n kube-system get daemonset kube-proxy -o jsonpath='{.status.numberReady}'
```

The first command prints a line such as `mode: nftables`. Use only the value after the colon, without quotes if there are any.

## Step 2: Read the Service values

```sh
kubectl -n starfleet get service probe -o jsonpath='{.spec.clusterIP}'
kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe -o jsonpath='{range .items[*].endpoints[?(@.conditions.ready==true)]}{.addresses[0]}{"\n"}{end}' | grep -c .
```

## Step 3: Save the report

```sh
MODE=$(kubectl -n kube-system get configmap kube-proxy -o jsonpath='{.data.config\.conf}' | grep -E '^mode:' | awk '{print $2}' | tr -d '"')
kubectl -n starfleet create configmap proxy-report \
  --from-literal=proxy-mode="$MODE" \
  --from-literal=proxy-pods-ready="$(kubectl -n kube-system get daemonset kube-proxy -o jsonpath='{.status.numberReady}')" \
  --from-literal=probe-cluster-ip="$(kubectl -n starfleet get service probe -o jsonpath='{.spec.clusterIP}')" \
  --from-literal=probe-endpoints="$(kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=probe -o jsonpath='{range .items[*].endpoints[?(@.conditions.ready==true)]}{.addresses[0]}{"\n"}{end}' | grep -c .)"
```

## Common pitfalls

> [!WARNING]
> The ConfigMap holds the requested mode. If the key is empty or missing, kube-proxy uses its default mode, which the grader treats as `iptables`. Do not copy quotes into the report value.

Submit with `astrona submit -c sections/section-020/module-01/labs/lab-01`. When you finish, remove the environment with `astrona destroy ats-084-lab-020-01-01`.
