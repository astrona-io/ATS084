---
draft: true
exam_objectives:
- Understanding kube-proxy and CNI Alternatives
---
# kube-proxy And Cilium Capstone

Solve this question on: `terminal`

The cluster runs without kube-proxy, and Cilium serves the Services. The Service `probe` in `starfleet` is broken, and the team needs a NodePort and a record of the datapath.

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-020-cap)"
```

1. Repair the Service `probe`: it must select the `probe` Pods, expose port 80 and forward to the container port named `http`.
2. Create a NodePort Service `probe-node` in `starfleet` that selects the `probe` Pods, uses port 80 forwarded to `http`, uses node port 30082 and uses only endpoints on the node that receives the connection.
3. Create the ConfigMap `datapath-report` in `starfleet` with the keys `kube-proxy-pods` (the number of Pods with the label `k8s-app=kube-proxy` in `kube-system`), `cilium-agents-ready` (the ready agents of the DaemonSet `cilium`), `probe-cluster-ip` and `probe-endpoints` (ready endpoint addresses of `probe`).

A request from `shuttle` to `http://probe.starfleet:80/healthz` must return 200.
