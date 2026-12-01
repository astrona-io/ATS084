# Rewrite, Stub And Hosts Entries In The Corefile — Solution

You solve this lab with one careful edit of the ConfigMap `coredns` and one new pod. Keep `astrona submit --watch` running in a second terminal: it grades the lab again and again while you work and records nothing. Each check below turns green as you finish its task.

## Step 1: look at the starting state

Read the live Corefile, the CoreDNS Deployment and the pods of the namespace:

```sh
kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}'
kubectl -n kube-system get deployment coredns
kubectl -n starfleet-084-030-02-01 get pods,services
```

The Corefile has one root server block, `.:53`. The graders check that it keeps the `errors`, `health`, `ready`, `kubernetes`, `forward`, `cache` and `reload` plugins, so you only add lines and never retype the file.

Save a copy of the Corefile before you change it:

```sh
kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' > Corefile.backup
```

If an edit goes wrong, this command puts the saved copy back:

```sh
kubectl -n kube-system create configmap coredns --from-file=Corefile=Corefile.backup --dry-run=client -o yaml | kubectl apply -f -
```

## Step 2: add the rewrite rule (check `rewrite-name`)

The `rewrite` plugin changes the name in a query before the `kubernetes` plugin looks it up. With `name exact`, only the exact name `status.lab.test` matches, and CoreDNS writes the original name back into the answer, so the client accepts it.

Open the ConfigMap in your editor:

```sh
kubectl -n kube-system edit configmap coredns
```

Inside the root server block, right after the line `ready`, add this line with the same indentation as the other plugins:

```
    rewrite name exact status.lab.test probe.starfleet-084-030-02-01.svc.cluster.local
```

Keep the editor open for the next two steps, or save and open it again later.

## Step 3: add the hosts entry (check `hosts-entry`)

The `hosts` plugin answers names from lines in the format of an `/etc/hosts` file. Without `fallthrough`, the plugin does not pass any other name on, and every name it does not know stops resolving. `fallthrough` sends those names on to the next plugin, here `kubernetes` and then `forward`.

Under the rewrite line, still in the root server block, add:

```
    hosts {
        192.0.2.10 legacy.lab.test
        fallthrough
    }
```

## Step 4: add the stub zone (check `stub-zone`)

A stub zone is a domain that CoreDNS sends to its own DNS server. You write it as a second server block. CoreDNS picks the server block with the longest zone that matches the query, so every name under `corp.test` goes to this block, and all other names stay in the root block.

At the end of the Corefile, after the closing `}` of the root server block, add:

```
corp.test:53 {
    errors
    cache 30
    forward . 192.0.2.53
}
```

Save and close the editor. `kubectl edit` sends the change only if the file is valid YAML; keep the Corefile indented under `Corefile: |`.

The kubelet copies the new ConfigMap into the CoreDNS pods, and the `reload` plugin notices the change. This takes about one to two minutes. Read the CoreDNS logs to see that the new configuration loaded without errors:

```sh
kubectl -n kube-system logs deployment/coredns --tail=20
```

A line from the `reload` plugin names the new configuration. If you see an error instead, CoreDNS keeps running with the old Corefile; fix the ConfigMap or put `Corefile.backup` back with the command from step 1.

## Step 5: create the tuned pod (check `tuned-pod`)

`dnsConfig` adds settings to the resolver file of a pod. With the default DNS policy, `ClusterFirst`, the kubelet still writes the CoreDNS address and the search list, and the `ndots` option replaces the default value of 5. With `ndots: 2`, a name with two or more dots is tried as written before the search list.

Save this as `pod-tuned.yaml`:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: tuned
  namespace: starfleet-084-030-02-01
  labels:
    app: tuned
spec:
  dnsConfig:
    options:
    - name: ndots
      value: "2"
  containers:
  - name: client
    image: curlimages/curl:8.22.0
    command: ["sh", "-c", "while true; do sleep 30; done"]
```

Apply it:

```sh
kubectl apply -f pod-tuned.yaml
kubectl -n starfleet-084-030-02-01 wait --for=condition=Ready pod/tuned --timeout=180s
```

## Step 6: test every name

After CoreDNS has reloaded, run these commands:

```sh
kubectl -n starfleet-084-030-02-01 exec shuttle -- curl -s -o /dev/null -w '%{http_code}\n' http://status.lab.test:9898/healthz
kubectl -n starfleet-084-030-02-01 exec lookup -- nslookup legacy.lab.test.
kubectl -n starfleet-084-030-02-01 exec lookup -- nslookup probe.starfleet-084-030-02-01.svc.cluster.local.
kubectl -n starfleet-084-030-02-01 exec tuned -- cat /etc/resolv.conf
kubectl -n starfleet-084-030-02-01 exec tuned -- curl -s -o /dev/null -w '%{http_code}\n' http://probe:9898/healthz
```

The first and last commands must print `200`. The first lookup must show the address `192.0.2.10`, and the second must show the cluster IP of the Service `probe`, which proves that `fallthrough` works. The resolver file of `tuned` must have an `options` line with `ndots:2`.

## Step 7: submit

When `astrona submit --watch` shows every check passing, stop it and run `astrona submit`. This grades the lab for real, ends the attempt and removes the lab.

## Common pitfalls

> [!WARNING]
> Do not replace the Corefile with a file typed from memory. A missing `kubernetes`, `ready` or `health` line breaks cluster names or makes the CoreDNS pods fail their probes, and the graders check that these plugins stay.
>
> Without `fallthrough` in the `hosts` block, the `hosts` plugin does not pass other names on, so `probe` and every other cluster name stop resolving.
>
> Put the stub zone in its own server block, outside the braces of `.:53`. A `forward` line for `corp.test` inside the root block is not what the task asks for.
>
> Do not test right after saving. The change needs one to two minutes to reach the pods and load; read the logs before you decide it failed.
