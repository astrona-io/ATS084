---
draft: true
exam_objectives:
- Customizing coreDNS for Services
---
# Rewrite A Name And Tune A Pod: Solution

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-030-02-01)"
```

## Step 1: Change the Corefile

Add the rewrite rule after the `ready` line of the root block and add the stub zone block at the end. The commands keep a copy of the current file and write a changed copy.

```sh
work="$(mktemp -d)"
kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' > "$work/Corefile"
awk '{print} $1=="ready" && !d {print "    rewrite name exact status.lab.test probe.starfleet.svc.cluster.local"; d=1}' "$work/Corefile" > "$work/Corefile.new"
printf '\ncorp.test:53 {\n    errors\n    cache 30\n    forward . 192.0.2.53\n}\n' >> "$work/Corefile.new"
kubectl -n kube-system create configmap coredns --from-file=Corefile="$work/Corefile.new" --dry-run=client -o yaml | kubectl apply -f -
```

## Step 2: Wait for the reload and test

CoreDNS checks the file about every 30 seconds, and the mounted file needs time to update.

```sh
kubectl -n kube-system logs deployment/coredns --tail=20
kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://status.lab.test:9898/healthz
```

Repeat the call until it prints `200`.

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
      value: "2"
  containers:
  - name: client
    image: curlimages/curl:8.22.0
    command: ["sh", "-c", "while true; do sleep 30; done"]
YAML
kubectl -n starfleet wait --for=condition=Ready pod/tuned --timeout=120s
kubectl -n starfleet exec tuned -- cat /etc/resolv.conf
```

## Common pitfalls

> [!WARNING]
> Do not replace the Corefile with a shorter file. Removing the `kubernetes` plugin or the health plugins breaks cluster DNS. Add lines to the existing file.

Submit with `astrona submit -c sections/section-030/module-02/labs/lab-01`. When you finish, remove the environment with `astrona destroy ats-084-lab-030-02-01`.
