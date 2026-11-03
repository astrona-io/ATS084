---
draft: true
exam_objectives:
- Configuring L4 Services
---
# Services Capstone

Solve this question on: `terminal`

The application in `starfleet` is behind the Service `probe`. A second backend, the Pod `legacy-backend` in `outpost`, must also be reachable from `starfleet` through a Service name.

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-010-cap)"
```

1. Repair the Service `probe`: it must select the `probe` Pods, expose port 80 and forward to the container port named `http`.
2. Create a Service `legacy` in `starfleet` without a selector that exposes port 9898, and give it an EndpointSlice that points to the Pod IP address of `legacy-backend`. Read the address from the live cluster.
3. Create a NodePort Service `probe-node` in `starfleet` that selects the `probe` Pods, uses port 80 forwarded to `http`, uses node port 30080 and sends traffic only to endpoints on the node that received it.
4. Create the ConfigMap `service-report` in `starfleet` with the keys `probe-cluster-ip`, the cluster IP of the Service `probe`, and `probe-endpoints`, the number of ready endpoint addresses of `probe`.

A request from `shuttle` to `http://probe.starfleet:80/healthz` and to `http://legacy.starfleet:9898/healthz` must return 200.
