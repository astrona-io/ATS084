---
draft: true
exam_objectives:
- Understanding kube-proxy and CNI Alternatives
---
# Verify Services Without kube-proxy

Solve this question on: `terminal`

This cluster runs without kube-proxy. Cilium serves the Services. Show that Services and node ports work and record the facts.

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-020-02-01)"
```

1. Create a NodePort Service `probe-node` in `starfleet` that selects the `probe` Pods, uses port 9898 and uses the node port 30081.
2. Create the ConfigMap `datapath-report` in `starfleet` with these keys: `kube-proxy-pods`, the number of Pods that have the label `k8s-app=kube-proxy` in `kube-system`; `cilium-agents-ready`, the number of ready Cilium agent Pods from the DaemonSet `cilium`; `probe-cluster-ip`, the cluster IP of the Service `probe`.

A request from `shuttle` to `http://probe.starfleet:9898/healthz` must return 200, and a request from `shuttle` to port 30081 on the internal address of a node must return 200.
