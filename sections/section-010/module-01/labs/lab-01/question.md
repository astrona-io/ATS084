---
draft: true
exam_objectives:
- Configuring L4 Services
---
# Repair And Expose The Probe Service

Solve this question on: `terminal`

The `probe` Deployment in `starfleet` runs two Pods. The Service `probe` in the same namespace should send traffic to both, but clients get no answer.

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-010-01-01)"
```

1. Repair the Service `probe`. Change only the Service.
2. Create a Service `probe-node` in `starfleet` of type NodePort that selects the `probe` Pods, uses port 9898 and uses the node port 30080.
3. Create a headless Service `probe-direct` in `starfleet` that selects the `probe` Pods and exposes port 9898.

A request from `shuttle` to `http://probe.starfleet:9898/healthz` must return 200.
