---
draft: true
exam_objectives:
- Configuring Pod Endpoint Availability
---
# Make A Deployment Safe To Disrupt

Solve this question on: `terminal`

The Deployment `web` in `starfleet` has 3 replicas and the default shutdown and rollout behavior. Make it safe to disrupt.

Connect to the cluster first. A kubeconfig is the file that tells `kubectl` which cluster and credentials to use.

```sh
export KUBECONFIG="$(astrona kubeconfig ats-084-lab-050-02-01)"
```

1. Set the rolling update strategy to `maxUnavailable` 0 and `maxSurge` 1.
2. Set `terminationGracePeriodSeconds` to 45 and add a `preStop` hook to the container `web` that waits 5 seconds.
3. Create a PodDisruptionBudget `web-pdb` in `starfleet` that selects the `web` Pods and requires at least 2 available Pods.
4. Create the ConfigMap `availability-report` in `starfleet` with the keys `grace-seconds` (the grace period of the Deployment) and `pdb-allowed` (the number of disruptions that the budget allows now).

After the rollout, three Pods must be ready and a request from `shuttle` to `http://web.starfleet:9898/healthz` must return 200.
