---
draft: true
exam_objectives:
- Configuring Pod Endpoint Availability
---
# Summary

A Pod does not stop at once. The API server sets a deletion timestamp, and the endpoint removal and the container shutdown start in parallel. This is the reason that requests fail during rollouts unless the Pod keeps serving for a short time after the stop signal.

## What you learned

The shutdown runs the `preStop` hook, then sends `SIGTERM`, then waits until the grace period ends and sends `SIGKILL`. A short `preStop` delay lets the endpoint update reach every node, and the grace period must cover the delay and the time the application needs to finish its requests. Terminating endpoints have `ready: false` and `terminating: true`, and they stay `serving` while the Pod still passes its probe.

A rolling update is limited by `maxUnavailable` and `maxSurge`. A PodDisruptionBudget limits voluntary evictions, which include node drains, and the Eviction API enforces it. A budget does not limit rollouts or node crashes.

- Use `exec` in start scripts so that the application receives `SIGTERM`.
- Check `disruptionsAllowed` after you create a budget.
- Do not use `--force` with a zero grace period on a healthy workload.
- Spread Pods over nodes so that one failure removes only some of them.

<!-- astrona:playground:destroy -->
