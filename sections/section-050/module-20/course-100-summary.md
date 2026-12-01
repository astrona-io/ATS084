# Summary

A pod does not stop at once. The API server sets a deletion timestamp, and two things start at the same time: the EndpointSlice controller marks the endpoint as not ready and terminating, and the kubelet starts the container shutdown. The kubelet runs the `preStop` hook, sends `SIGTERM`, and sends `SIGKILL` when the grace period ends. Because the endpoint change needs time to reach every node, an application that exits at once on `SIGTERM` loses the connections that are still on their way.

A short `preStop` delay closes that gap. The `sleep` action runs inside the kubelet and needs no shell in the image. The grace period counts from the start of the hook, so it must cover the hook and the time the application needs to finish its requests. A terminating endpoint has `ready: false` and `terminating: true`, and it stays `serving` while the pod passes its readiness probe, which lets kube-proxy drain connections when no other endpoint is left.

A rolling update is limited by `maxSurge` and `maxUnavailable`, and `minReadySeconds` makes a new pod prove itself before it counts as available. A PodDisruptionBudget limits voluntary evictions, such as those of a node drain. The API server enforces it in the Eviction API and answers `429 Too Many Requests` when an eviction would break it. `unhealthyPodEvictionPolicy: AlwaysAllow` lets a drain evict running pods that are not ready, so a broken pod cannot block it.

Key facts to remember:

- A budget sets `minAvailable` or `maxUnavailable`, never both.
- A budget does not limit Deployment rollouts or node crashes.
- Check `ALLOWED DISRUPTIONS` after you create a budget; zero blocks every drain.
- `--grace-period=0 --force` skips the shutdown sequence.

<!-- astrona:playground:destroy -->
