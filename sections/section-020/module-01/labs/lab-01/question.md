---
draft: true
exam_objectives:
- Understanding kube-proxy and CNI Alternatives
---
# Record The kube-proxy State

Solve this question on: `terminal`

The platform team wants a record of how Services are implemented on this cluster. Read the values from the live cluster. Do not guess them.

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-020-01-01)"
```

Create the ConfigMap `proxy-report` in the namespace `starfleet` with these keys:

1. `proxy-mode`: the value of `mode` in the `config.conf` file of the ConfigMap `kube-proxy` in `kube-system`.
2. `proxy-pods-ready`: the number of kube-proxy Pods that are ready, from the status of the DaemonSet `kube-proxy`.
3. `probe-cluster-ip`: the cluster IP of the Service `probe` in `starfleet`.
4. `probe-endpoints`: the number of ready endpoint addresses of the Service `probe`.

The grader reads the same values from the live API and compares them with your ConfigMap. Do not change kube-proxy or any workload.
