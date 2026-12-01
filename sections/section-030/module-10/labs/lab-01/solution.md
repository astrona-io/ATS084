# Publish Headless, Pod And Alias Records — Solution

You solve this lab with two Services, one recreated pod and one ConfigMap. Keep `astrona submit --watch` running in a second terminal: it grades the lab again and again while you work and records nothing. Each check below turns green as you finish its task.

## Step 1: look at the starting state

Look at the pods, their labels and the Services in both namespaces:

```sh
kubectl -n starfleet-084-030-01-01 get pods --show-labels -o wide
kubectl -n starfleet-084-030-01-01 get services
kubectl -n outpost-084-030-01-01 get services
```

The two `probe` pods carry `app: probe`. The pod `beacon` carries `app: beacon`, so no Service selects it yet. Only the ClusterIP Service `probe` exists.

## Step 2: create the headless Service (check `headless-service`)

A headless Service is a Service with `clusterIP: None`. It gets no virtual IP address. Instead, CoreDNS answers its name with the IP addresses of the ready pods behind it, and it serves one record per pod. Naming the port `http` also gives the Service an SRV record, `_http._tcp.probe-pods.starfleet-084-030-01-01.svc.cluster.local`.

Save this as `service-probe-pods.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe-pods
  namespace: starfleet-084-030-01-01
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

Apply it:

```sh
kubectl apply -f service-probe-pods.yaml
```

Then check that the EndpointSlice lists the ready `probe` pods:

```sh
kubectl -n starfleet-084-030-01-01 get endpointslices -l kubernetes.io/service-name=probe-pods
```

## Step 3: give beacon its own name (check `beacon-record`)

CoreDNS creates a name for one pod only when the pod sets `spec.hostname` and `spec.subdomain`, and a headless Service with the same name as the subdomain exists in the same namespace. The name then has the form `<hostname>.<subdomain>.<namespace>.svc.cluster.local`. The pod must also be ready and selected by the Service, so it needs the label `app: probe`.

Kubernetes does not let you change `hostname` or `subdomain` on a running pod, so delete `beacon` and create it again. Save this as `pod-beacon.yaml`:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: beacon
  namespace: starfleet-084-030-01-01
  labels:
    app: probe
spec:
  hostname: beacon
  subdomain: probe-pods
  containers:
  - name: probe
    image: ghcr.io/stefanprodan/podinfo:6.15.0
    ports:
    - name: http
      containerPort: 9898
    readinessProbe:
      httpGet:
        path: /readyz
        port: 9898
```

Delete the old pod and apply the file:

```sh
kubectl -n starfleet-084-030-01-01 delete pod beacon
kubectl apply -f pod-beacon.yaml
kubectl -n starfleet-084-030-01-01 wait --for=condition=Ready pod/beacon --timeout=180s
```

## Step 4: create the alias in outpost (check `alias-service`)

An ExternalName Service has no selector and no endpoints. CoreDNS answers its name with a CNAME record, a DNS record that points one name to another name. The client then resolves that target name and connects to it directly; no proxy sits in between.

Save this as `service-probe-alias.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe-alias
  namespace: outpost-084-030-01-01
spec:
  type: ExternalName
  externalName: probe.starfleet-084-030-01-01.svc.cluster.local
```

Apply it:

```sh
kubectl apply -f service-probe-alias.yaml
```

Use the full name of the target. A short name such as `probe` would be looked up in the client's own namespace, `outpost-084-030-01-01`, where no Service `probe` exists.

## Step 5: record the DNS facts (check `dns-report`)

Read the three values from the live cluster. The cluster domain is the first zone on the `kubernetes` line of the Corefile, the search line comes from the resolver file of `shuttle`, and the DNS address is the cluster IP of the Service `kube-dns`:

```sh
kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}'
kubectl -n starfleet-084-030-01-01 exec shuttle -- cat /etc/resolv.conf
kubectl -n kube-system get service kube-dns -o jsonpath='{.spec.clusterIP}'
```

Put the values in shell variables and create the ConfigMap:

```sh
CLUSTER_DOMAIN=$(kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' | awk '$1 == "kubernetes" {print $2; exit}')
FIRST_SEARCH=$(kubectl -n starfleet-084-030-01-01 exec shuttle -- cat /etc/resolv.conf | awk '$1 == "search" {print $2; exit}')
KUBE_DNS_IP=$(kubectl -n kube-system get service kube-dns -o jsonpath='{.spec.clusterIP}')
kubectl -n starfleet-084-030-01-01 create configmap dns-report \
  --from-literal=cluster-domain="$CLUSTER_DOMAIN" \
  --from-literal=first-search="$FIRST_SEARCH" \
  --from-literal=kube-dns-ip="$KUBE_DNS_IP"
```

With the default DNS policy, the first search domain of a pod is `<its namespace>.svc.<cluster domain>`, so for `shuttle` it ends in `.svc.cluster.local`.

## Step 6: test the names

Send one request to each name. Each command must print `200`:

```sh
kubectl -n starfleet-084-030-01-01 exec shuttle -- curl -s -o /dev/null -w '%{http_code}\n' http://probe-pods:9898/healthz
kubectl -n starfleet-084-030-01-01 exec shuttle -- curl -s -o /dev/null -w '%{http_code}\n' http://beacon.probe-pods.starfleet-084-030-01-01.svc.cluster.local:9898/healthz
kubectl -n outpost-084-030-01-01 exec drifter -- curl -s -o /dev/null -w '%{http_code}\n' http://probe-alias:9898/healthz
```

## Step 7: submit

When `astrona submit --watch` shows every check passing, stop it and run `astrona submit`. This grades the lab for real, ends the attempt and removes the lab.

## Common pitfalls

> [!WARNING]
> Do not turn the existing Service `probe` into a headless Service. The task needs a new Service, and Kubernetes does not let you change `clusterIP` on an existing Service anyway.
>
> A pod with only `subdomain` and no `hostname` gets no name of its own. Set both fields, and make sure the headless Service has exactly the name of the subdomain.
>
> Point `externalName` at the full name `probe.starfleet-084-030-01-01.svc.cluster.local`, not at an IP address and not at the short name `probe`.
>
> Copy the report values from the cluster, not from memory: the graders compare them with the live Corefile, the live `resolv.conf` of `shuttle` and the live Service `kube-dns`.
