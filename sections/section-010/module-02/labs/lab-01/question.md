---
draft: true
exam_objectives:
- Configuring L4 Services
---
# Map Named Ports And Pin A Client

Solve this question on: `terminal`

The Service `probe` in `starfleet` accepts connections on port 80, but the application Pods listen on the container ports named `http` (9898) and `metrics` (9797). Clients get no answer.

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-010-02-01)"
```

1. Make the Service `probe` expose port 80 and forward it to the container port named `http`. Use the port name `http` for that entry.
2. Add a second port named `metrics` to the Service `probe`: port 9797 forwarding to the container port named `metrics`.
3. Make the Service keep each client IP address on one Pod, with an affinity timeout of 600 seconds.
4. Create a NodePort Service `probe-node` in `starfleet` that selects the `probe` Pods, uses port 80 forwarded to the container port `http`, and keeps the client source address by using only local endpoints.

A request from `shuttle` to `http://probe.starfleet:80/healthz` and to `http://probe.starfleet:9797/metrics` must return 200.
