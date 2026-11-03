---
draft: true
exam_objectives:
- Configuring Pod Endpoint Availability
---
# Summary

The kubelet runs three probes with different consequences. A startup probe holds back the other two until the application has started. A liveness probe restarts a container that is stuck. A readiness probe removes a Pod from the endpoints of its Services without restarting it.

## What you learned

Each probe uses one mechanism (HTTP, TCP, command or gRPC) and the same timing fields: initial delay, period, timeout, success threshold and failure threshold. The time to act on a fault is about the period multiplied by the failure threshold. The readiness result moves from the kubelet into the Pod `Ready` condition, then into the `ready`, `serving` and `terminating` conditions of the EndpointSlice endpoints, and then into the node rules for new connections.

A Deployment without a readiness probe sends traffic to Pods that cannot serve yet. A liveness probe that checks a shared dependency restarts every Pod when the dependency fails.

- Use a startup probe for slow applications instead of a long liveness delay.
- Keep the liveness check limited to the process itself.
- A Pod that leaves the endpoints keeps its open connections.
- A failing rollout often means a failing readiness probe.

<!-- astrona:playground:destroy -->
