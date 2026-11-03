---
draft: true
exam_objectives:
- Troubleshooting Service Network Traffic
---
# Find And Fix Three Service Faults

Solve this question on: `terminal`

Three Services in `starfleet` do not work: `orders`, `billing` and `catalog`. Each Service has a different fault. Find the cause of each one and repair it.

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-040-01-01)"
```

1. Repair the three Services so that a request from `shuttle` to each of `http://orders.starfleet:9898/healthz`, `http://billing.starfleet:9898/healthz` and `http://catalog.starfleet:9898/healthz` returns 200. Do not delete the Deployments or the Services.
2. Create the ConfigMap `fault-report` in `starfleet` with the keys `orders-cause`, `billing-cause` and `catalog-cause`. Each value is one of `selector`, `target-port`, `readiness` or `protocol`, and it names the original cause of that Service.

Use the order of checks: Service object, EndpointSlice, Pods and ports.
