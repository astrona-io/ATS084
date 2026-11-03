---
draft: true
exam_objectives:
- Troubleshooting Service Network Traffic
---
# Service Troubleshooting Capstone

Solve this question on: `terminal`

Three Services in `starfleet` do not work: `shipping`, `inventory` and `returns`. Find the cause of each and repair it without deleting the Deployments or Services.

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-040-cap)"
```

1. Repair the Services so that a request from `shuttle` to each of `http://shipping.starfleet:9898/healthz`, `http://inventory.starfleet:9898/healthz` and `http://returns.starfleet:9898/healthz` returns 200.
2. Create the ConfigMap `fault-report` in `starfleet` with the keys `shipping-cause`, `inventory-cause` and `returns-cause`. Each value is one of `selector`, `target-port`, `readiness` or `protocol` and names the original cause.

Use the order of checks and read the EndpointSlice of each Service before you change anything.
