# Summary

A Service port entry has three numbers. `port` is the port on the cluster IP, `targetPort` is the port of the container, and `nodePort` is the port that kube-proxy opens on every node. A missing `targetPort` equals `port`, which hides a fault when the container listens on another port. A named `targetPort` refers to a container port name, the EndpointSlice controller resolves it for each pod, and the EndpointSlice stores the number it found.

A Service with more than one port needs a unique name on each port. Each port has one protocol, TCP, UDP or SCTP, so the same number over two protocols needs two entries. `appProtocol` names the application protocol for implementations that read it; Kubernetes itself does not act on it.

The traffic policies are strict rules. `externalTrafficPolicy: Local` keeps traffic from outside the cluster on the node that received it and keeps the client source address, and a LoadBalancer Service gets a `healthCheckNodePort` so the load balancer avoids nodes without a local endpoint. `internalTrafficPolicy: Local` does the same for traffic from pods. Both drop the connection when the node has no ready local endpoint. `sessionAffinity: ClientIP` keeps one source address on one pod until the timeout, which is 10800 seconds by default.

Topology-aware routing is a preference. `trafficDistribution: PreferSameZone` and `PreferSameNode` make the EndpointSlice controller write `forZones` or `forNodes` hints, and kube-proxy keeps the endpoints whose hint matches its zone or node, falling back to the rest of the cluster when none match. `PreferClose` is the deprecated name of `PreferSameZone`. The older annotation `service.kubernetes.io/topology-mode: Auto` balances endpoints by allocatable CPU, has safeguards that remove all hints, and takes precedence over the field. A `Local` traffic policy takes precedence over both.

- Read the EndpointSlice to see resolved target ports and hints.
- `Local` policies never fall back to another node; preferences always do.
- Session affinity uses only the source IP address.
- None of these fields changes the cluster IP.

<!-- astrona:playground:destroy -->
