---
draft: true
exam_objectives:
- Configuring Pod Endpoint Availability
---
# Endpoint Availability Capstone

Solve this question on: `terminal`

The Deployment `api` in `starfleet` has 3 replicas and is served by the Service `api`. Its containers restart in a loop, and it has no safe shutdown. Repair it.

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-050-cap)"
```

1. Fix the liveness probe so that it checks `/healthz` on port 9898.
2. Add a readiness probe: HTTP GET `/readyz` on port 9898 with a period of 5 seconds.
3. Set `terminationGracePeriodSeconds` to 40 and add a `preStop` hook to the container `api` that waits 5 seconds.
4. Create a PodDisruptionBudget `api-pdb` in `starfleet` that selects the `api` Pods and allows at most 1 unavailable Pod.
5. Create the ConfigMap `availability-report` in `starfleet` with the keys `ready-endpoints` (ready endpoint addresses of the Service `api`) and `pdb-allowed` (the disruptions that the budget allows now).

After the rollout, three Pods must be ready and a request from `shuttle` to `http://api.starfleet:9898/healthz` must return 200.
