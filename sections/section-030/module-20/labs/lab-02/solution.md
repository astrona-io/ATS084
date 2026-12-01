# Set The DNS Policy Of A Pod — Solution

You solve this lab with two pod files. Keep `astrona submit --watch` running in a second terminal: it grades the lab again and again while you work and records nothing. Each check below turns green as you finish its task.

## Step 1: look at the starting state

Read the Service `kube-dns` and the resolver file of the existing pod `shuttle`:

```sh
kubectl -n kube-system get service kube-dns
kubectl -n starfleet-084-030-02-02 exec shuttle -- cat /etc/resolv.conf
```

`shuttle` uses the DNS policy `ClusterFirst`. The kubelet, the node agent that starts pods, writes its `/etc/resolv.conf` with the cluster IP of `kube-dns`, three search domains and `ndots:5`. The DNS policy of a pod cannot change after the pod is created, so both tasks need new pods.

## Step 2: create the pod tuned (checks `tuned-resolver` and `tuned-lookup`)

With `dnsPolicy: None`, the kubelet ignores the cluster settings and writes `/etc/resolv.conf` only from the `dnsConfig` field of the pod. Every nameserver, search domain and option must therefore be in the pod spec. Read the cluster IP of `kube-dns`:

```sh
kubectl -n kube-system get service kube-dns -o jsonpath='{.spec.clusterIP}{"\n"}'
```

Save this as `pod-tuned.yaml`, and replace `<KUBE_DNS_IP>` with the address that the command printed. The search domain lets the short name `probe` resolve, and `ndots: 1` makes the resolver try the search domain only for names without a dot:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: tuned
  namespace: starfleet-084-030-02-02
  labels:
    app: tuned
spec:
  dnsPolicy: "None"
  dnsConfig:
    nameservers:
    - <KUBE_DNS_IP>
    searches:
    - starfleet-084-030-02-02.svc.cluster.local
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
```

Then check the result. The resolver file shows one nameserver, one search domain and `ndots:1`:

```sh
kubectl -n starfleet-084-030-02-02 wait --for=condition=Ready pod/tuned --timeout=120s
kubectl -n starfleet-084-030-02-02 exec tuned -- cat /etc/resolv.conf
```

## Step 3: create the pod scout (check `scout-host-network`)

A pod with `hostNetwork: true` shares the network namespace of the node. With the default policy `ClusterFirst`, such a pod gets the resolver file of the node and cannot resolve Service names. The policy `ClusterFirstWithHostNet` tells the kubelet to write the cluster DNS settings for it instead. Save this as `pod-scout.yaml`:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: scout
  namespace: starfleet-084-030-02-02
  labels:
    app: scout
spec:
  hostNetwork: true
  dnsPolicy: ClusterFirstWithHostNet
  containers:
  - name: client
    image: curlimages/curl:8.22.0
    command: ["sh", "-c", "while true; do sleep 30; done"]
```

Apply it:

```sh
kubectl apply -f pod-scout.yaml
```

Then check the result. The resolver file names the cluster IP of `kube-dns`:

```sh
kubectl -n starfleet-084-030-02-02 wait --for=condition=Ready pod/scout --timeout=120s
kubectl -n starfleet-084-030-02-02 exec scout -- cat /etc/resolv.conf
```

## Step 4: test both pods

Send one request from each new pod. Both commands must print `200`:

```sh
kubectl -n starfleet-084-030-02-02 exec tuned -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe:9898/healthz
kubectl -n starfleet-084-030-02-02 exec scout -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://probe.starfleet-084-030-02-02.svc.cluster.local:9898/healthz
```

## Step 5: submit

When `astrona submit --watch` shows every check passing, stop it and run `astrona submit`. This grades the lab for real, ends the attempt and removes the lab.

## Common pitfalls

> [!WARNING]
> Do not use `dnsPolicy: None` without `dnsConfig.nameservers`. The API server rejects the pod, because the kubelet has no nameserver to write.
>
> Do not write the `ndots` value as a number. The `value` field of a DNS option is a string, so write `"1"`.
>
> Do not add the default search domains to `tuned`. The grader accepts exactly one search domain.
>
> Do not leave `scout` on `ClusterFirst`. A host-network pod with that policy gets the resolver file of the node and cannot resolve the name of `probe`.
>
> Do not try to edit the DNS policy of a running pod. Delete the pod and create it again.
