---
draft: true
exam_objectives:
- Configuring Pod Endpoint Availability
---
# Add Probes To A Deployment

Solve this question on: `terminal`

The Deployment `web` in `starfleet` has no probes. Add three probes to its container `web`, which listens on port 9898 and is served by the Service `web`.

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-050-01-01)"
```

1. Add a startup probe: HTTP GET `/healthz` on port 9898, period 2 seconds, failure threshold 30.
2. Add a liveness probe: HTTP GET `/healthz` on port 9898, initial delay 10 seconds, period 10 seconds.
3. Add a readiness probe: HTTP GET `/readyz` on port 9898, period 5 seconds, failure threshold 2.
4. Create the ConfigMap `probe-report` in `starfleet` with the keys `ready-endpoints` (the number of ready endpoint addresses of the Service `web`) and `readiness-path` (the readiness path that the Deployment uses).

After the rollout, two Pods must be ready and a request from `shuttle` to `http://web.starfleet:9898/healthz` must return 200.
