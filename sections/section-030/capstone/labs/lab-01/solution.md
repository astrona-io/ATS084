# Repair And Customize Cluster DNS — Solution

You solve this lab with two Service fixes, one Corefile edit, one pod and one ConfigMap. Keep `astrona submit --watch` running in a second terminal: it grades the lab again and again while you work and records nothing. Each check below turns green as you finish its task.

## Step 1: look at the starting state

Look at the Services in both namespaces and at the Corefile:

```sh
kubectl -n starfleet-084-030-cap get services,pods
kubectl -n outpost-084-030-cap get services -o wide
kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}'
```

`probe-pods` shows a cluster IP address, so it is not headless. `probe-alias` shows the external name `probe.outpost-084-030-cap.svc.cluster.local`, and no Service `probe` exists in `outpost-084-030-cap`.

## Step 2: recreate probe-pods as headless (check `headless-repaired`)

Kubernetes does not let you change `spec.clusterIP` of an existing Service, so delete the Service and create it again with `clusterIP: None`. Save this as `service-probe-pods.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe-pods
  namespace: starfleet-084-030-cap
spec:
  clusterIP: None
  selector:
    app: probe
  ports:
  - name: http
    protocol: TCP
    port: 9898
    targetPort: 9898
```

Delete the old Service and apply the file:

```sh
kubectl -n starfleet-084-030-cap delete service probe-pods
kubectl apply -f service-probe-pods.yaml
```

## Step 3: point the alias at probe (check `alias-repaired`)

An ExternalName Service makes CoreDNS answer with a CNAME record that points to `externalName`. The target must be the full name of `probe`, because a short name would be looked up in the client's namespace. Save this as `service-probe-alias.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe-alias
  namespace: outpost-084-030-cap
spec:
  type: ExternalName
  externalName: probe.starfleet-084-030-cap.svc.cluster.local
```

Apply it:

```sh
kubectl apply -f service-probe-alias.yaml
```

## Step 4: add the rewrite rule (check `rewrite-name`)

Save a copy of the Corefile first, so you can go back if the edit goes wrong, then open the ConfigMap:

```sh
kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' > Corefile.backup
kubectl -n kube-system edit configmap coredns
```

Inside the root server block `.:53`, right after the line `ready`, add this line with the same indentation as the other plugins, then save and close the editor:

```
    rewrite name exact status.lab.test probe.starfleet-084-030-cap.svc.cluster.local
```

The kubelet copies the new ConfigMap into the CoreDNS pods, and the `reload` plugin loads it within about one to two minutes. Read the logs to see that the new configuration loaded without an error:

```sh
kubectl -n kube-system logs deployment/coredns --tail=20
```

If the logs show an error, put the saved copy back and try again:

```sh
kubectl -n kube-system create configmap coredns --from-file=Corefile=Corefile.backup --dry-run=client -o yaml | kubectl apply -f -
```

## Step 5: create the tuned pod (check `tuned-pod`)

With `dnsPolicy: None`, the kubelet ignores the cluster DNS settings and writes the resolver file only from `dnsConfig`. That is why you must give the nameserver yourself. Read the cluster IP of `kube-dns`:

```sh
kubectl -n kube-system get service kube-dns -o jsonpath='{.spec.clusterIP}{"\n"}'
```

Save this as `pod-tuned.yaml`, and replace `<KUBE_DNS_IP>` with the address you just printed:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: tuned
  namespace: starfleet-084-030-cap
  labels:
    app: tuned
spec:
  dnsPolicy: "None"
  dnsConfig:
    nameservers:
    - <KUBE_DNS_IP>
    searches:
    - starfleet-084-030-cap.svc.cluster.local
    options:
    - name: ndots
      value: "1"
  containers:
  - name: client
    image: curlimages/curl:8.22.0
    command: ["sh", "-c", "while true; do sleep 30; done"]
```

Apply it:

```sh
kubectl apply -f pod-tuned.yaml
kubectl -n starfleet-084-030-cap wait --for=condition=Ready pod/tuned --timeout=180s
```

With `ndots: 1`, a short name such as `probe` has fewer dots than one, so the resolver still tries the search domain first and finds `probe.starfleet-084-030-cap.svc.cluster.local`.

## Step 6: record the DNS facts (check `report-values`)

Count the ready endpoint addresses of the headless Service after it exists, then create the ConfigMap:

```sh
CLUSTER_DOMAIN=$(kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' | awk '$1 == "kubernetes" {print $2; exit}')
KUBE_DNS_IP=$(kubectl -n kube-system get service kube-dns -o jsonpath='{.spec.clusterIP}')
READY_COUNT=$(kubectl -n starfleet-084-030-cap get endpointslices -l kubernetes.io/service-name=probe-pods -o jsonpath='{range .items[*].endpoints[?(@.conditions.ready==true)]}{.addresses[0]}{"\n"}{end}' | grep -c .)
kubectl -n starfleet-084-030-cap create configmap dns-report \
  --from-literal=cluster-domain="$CLUSTER_DOMAIN" \
  --from-literal=kube-dns-ip="$KUBE_DNS_IP" \
  --from-literal=headless-addresses="$READY_COUNT"
```

With both `probe` replicas ready, `READY_COUNT` is 2.

## Step 7: test every name

After CoreDNS has reloaded, each command must print `200`:

```sh
kubectl -n outpost-084-030-cap exec drifter -- curl -s -o /dev/null -w '%{http_code}\n' http://probe-alias:9898/healthz
kubectl -n starfleet-084-030-cap exec shuttle -- curl -s -o /dev/null -w '%{http_code}\n' http://status.lab.test:9898/healthz
kubectl -n starfleet-084-030-cap exec tuned -- curl -s -o /dev/null -w '%{http_code}\n' http://probe:9898/healthz
```

## Step 8: submit

When `astrona submit --watch` shows every check passing, stop it and run `astrona submit`. This grades the lab for real, ends the attempt and removes the lab.

## Common pitfalls

> [!WARNING]
> `kubectl edit` or `kubectl apply` cannot turn a ClusterIP Service into a headless one; the API server rejects the change of `clusterIP`. Delete and recreate the Service.
>
> With `dnsPolicy: None` and no nameserver in `dnsConfig`, the API server rejects the pod. Use the real cluster IP of `kube-dns`, not an address from memory.
>
> Do not retype the Corefile. The grader checks that `errors`, `health`, `ready`, `kubernetes`, `forward`, `cache` and `reload` stay in the root server block.
>
> Create `dns-report` after `probe-pods` is headless and its endpoints are ready, or the count is wrong.
