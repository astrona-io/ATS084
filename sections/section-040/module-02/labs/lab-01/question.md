---
draft: true
exam_objectives:
- Troubleshooting Service Network Traffic
---
# Collect Evidence With A Debug Container

Solve this question on: `terminal`

The platform team needs network evidence from the running `probe` Pod, which has no shell and no tools. Use an ephemeral container.

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-040-02-01)"
```

1. Add an ephemeral container named `inspector` with the image `busybox:1.36.1` to the `probe` Pod in `starfleet`. The container must keep running.
2. From the `inspector` container, read the address of the Pod and the listening TCP port of the application.
3. Create the ConfigMap `evidence` in `starfleet` with the keys `pod-name`, `pod-ip` (the address that you read inside the Pod), `node-name` (the node that runs the Pod) and `listening-port` (the port the application listens on).

The grader compares the values with the live cluster.
