# Summary

The kubelet runs three kinds of probes, and each has its own consequence. A startup probe holds back the other two until the application has started. A liveness probe restarts a container that has stopped working. A readiness probe takes a pod out of the traffic of its Services without restarting it. Each probe uses one mechanism, HTTP, TCP, a command or gRPC, and the same timing fields. The time a probe needs to act is about its period multiplied by its failure threshold.

A readiness result travels in hops. The kubelet sets the pod condition `Ready`, the EndpointSlice controller turns it into the conditions of an endpoint, and kube-proxy or the network plugin turns those into node rules for new connections. An endpoint has three conditions: `serving` follows the pod's readiness, `terminating` marks a pod that is shutting down, and `ready` is serving and not terminating. Normal Service traffic uses only ready endpoints, and open connections are not closed when a pod becomes not ready.

Two settings change who counts as ready. A readiness gate adds a pod condition that an outside controller must set to `True`, through the `status` subresource, before the kubelet marks the pod `Ready`. `publishNotReadyAddresses: true` makes a Service publish every selected pod as ready, which lets the members of a clustered application find each other through a headless Service.

Key facts to remember:

- Keep the liveness check to the process itself; a shared dependency in it restarts every pod at once.
- A Deployment without a readiness probe sends traffic to pods as soon as their containers start.
- A missing gate condition counts as `False`, and each new pod starts without it.
- Put `publishNotReadyAddresses` only on a Service meant for peers, never on the one clients call.

<!-- astrona:playground:destroy -->
