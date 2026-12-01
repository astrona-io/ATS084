# Allocate Service Addresses For Two IP Families — Solution

You solve this lab with three Services and one ServiceCIDR. Keep `astrona submit --watch` running in a second terminal: it grades the lab again and again while you work and records nothing. Each check below turns green as you finish its task.

## Step 1: look at the starting state

Read the Service ranges, the families of `probe`, and the addresses that are already taken:

```sh
kubectl get servicecidr
kubectl -n starfleet-084-010-03-01 get service probe -o jsonpath='{.spec.ipFamilyPolicy} {.spec.ipFamilies} {.spec.clusterIPs}{"\n"}'
kubectl get ipaddress
```

The ServiceCIDR `kubernetes` holds an IPv4 and an IPv6 range, so the cluster is dual-stack. The Service `probe` is `SingleStack` with one IPv4 address. Each IPAddress object is one allocated cluster IP, and the `PARENTREF` column names the Service that owns it.

## Step 2: make probe dual-stack (check `probe-dual-stack`)

The API server (`kube-apiserver`) allocates the missing family when you change `ipFamilyPolicy` on an existing Service, and it keeps the address the Service already has. The first entry of `ipFamilies` cannot change, so it must stay `IPv4`. Use `kubectl apply`, not delete and create: a new Service would get a new IPv4 address.

Save this as `service-probe.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe
  namespace: starfleet-084-010-03-01
spec:
  ipFamilyPolicy: RequireDualStack
  ipFamilies:
  - IPv4
  - IPv6
  selector:
    app: probe
  ports:
  - port: 9898
    targetPort: 9898
```

Apply it:

```sh
kubectl apply -f service-probe.yaml
```

Then check the result:

```sh
kubectl -n starfleet-084-010-03-01 get service probe -o jsonpath='{.spec.clusterIPs}{"\n"}'
kubectl -n starfleet-084-010-03-01 get configmap probe-start -o jsonpath='{.data.cluster-ip}{"\n"}'
```

The first address in `clusterIPs` must be the same as the address in `probe-start`. The second address comes from `fd00:10:96::/112`.

## Step 3: give probe-fixed a static address (check `probe-static-ip`)

The address `10.96.0.50` lies in the static band of `10.96.0.0/16`, which runs from `10.96.0.1` to `10.96.1.0`. The API server fills the upper band first when it picks addresses itself, so a fixed address in the lower band is unlikely to be taken.

Save this as `service-probe-fixed.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe-fixed
  namespace: starfleet-084-010-03-01
spec:
  clusterIP: 10.96.0.50
  selector:
    app: probe
  ports:
  - port: 9898
    targetPort: 9898
```

Apply it:

```sh
kubectl apply -f service-probe-fixed.yaml
```

Then check the result:

```sh
kubectl get ipaddress 10.96.0.50
```

The `PARENTREF` column shows `services/starfleet-084-010-03-01/probe-fixed`.

## Step 4: add the ServiceCIDR (check `servicecidr-extra`)

A ServiceCIDR adds a Service range without a change to the API server flags. It is cluster-scoped, so it has no namespace.

Save this as `servicecidr-starfleet-extra.yaml`:

```yaml
apiVersion: networking.k8s.io/v1
kind: ServiceCIDR
metadata:
  name: starfleet-extra
spec:
  cidrs:
  - 10.97.0.0/24
```

Apply it:

```sh
kubectl apply -f servicecidr-starfleet-extra.yaml
```

Then check the result:

```sh
kubectl wait --for=condition=Ready servicecidr/starfleet-extra --timeout=60s
```

The command returns when the control plane has set the `Ready` condition to `True`. Only then does the API server accept addresses from `10.97.0.0/24`.

## Step 5: give probe-extra an address from the new range (check `probe-extra-ip`)

A Service with an empty `clusterIP` still gets an address from `10.96.0.0/16`, because that range has free addresses. To use the new range, set the address yourself.

Save this as `service-probe-extra.yaml`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: probe-extra
  namespace: starfleet-084-010-03-01
spec:
  clusterIP: 10.97.0.20
  selector:
    app: probe
  ports:
  - port: 9898
    targetPort: 9898
```

Apply it:

```sh
kubectl apply -f service-probe-extra.yaml
```

Then check the result:

```sh
kubectl get ipaddress 10.97.0.20
```

The `PARENTREF` column shows `services/starfleet-084-010-03-01/probe-extra`.

## Step 6: test every address from shuttle (checks `probe-dual-stack`, `probe-static-ip` and `probe-extra-ip`)

Send one request to each cluster IP from the pod `shuttle`. Put the IPv6 address in square brackets, and pass `-g` so that `curl` does not read the brackets as a pattern:

```sh
PROBE_IPV6=$(kubectl -n starfleet-084-010-03-01 get service probe -o jsonpath='{.spec.clusterIPs[1]}')
kubectl -n starfleet-084-010-03-01 exec shuttle -- curl -s -g -m 5 "http://[$PROBE_IPV6]:9898/"
kubectl -n starfleet-084-010-03-01 exec shuttle -- curl -s -m 5 http://10.96.0.50:9898/
kubectl -n starfleet-084-010-03-01 exec shuttle -- curl -s -m 5 http://10.97.0.20:9898/
```

Each command must print the JSON reply of podinfo, which has a `"hostname"` field.

## Step 7: submit

When `astrona submit --watch` shows every check passing, stop it and run `astrona submit`. This grades the lab for real, ends the attempt and removes the lab.

## Common pitfalls

> [!WARNING]
> Do not delete and create the Service `probe` again. The new Service gets another IPv4 address, and the check compares it with `probe-start`.
>
> Do not put `IPv6` first in `ipFamilies`. The API server rejects a change of the primary family on an existing Service.
>
> Do not create `probe-extra` before the ServiceCIDR `starfleet-extra` is ready. The API server rejects a cluster IP that lies outside every ready ServiceCIDR.
>
> Do not add `10.97.0.0/24` with a second range in the same ServiceCIDR. The check expects the single range `10.97.0.0/24`.
