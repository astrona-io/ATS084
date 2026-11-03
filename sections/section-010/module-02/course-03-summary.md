---
draft: true
exam_objectives:
- Configuring L4 Services
---
# Summary

A Service port entry has three numbers. `port` is the port on the cluster IP, `targetPort` is the port of the container, and `nodePort` is the port on every node. A missing `targetPort` equals `port`, which hides faults when the container listens elsewhere. A named `targetPort` refers to a container port name and is resolved for each Pod, and the EndpointSlice stores the resolved number.

## What you learned

A Service with more than one port needs a unique name on each port. Each port has one protocol, TCP, UDP or SCTP, so the same number over two protocols needs two entries. `appProtocol` is a hint for the application layer and is not enforced.

Traffic policy fields change the endpoint set or the choice among the endpoints. `externalTrafficPolicy: Local` keeps traffic on the node that received it and keeps the client source address, but a node without a local ready endpoint drops the connection. `internalTrafficPolicy: Local` does the same for traffic from Pods. `trafficDistribution: PreferClose` is a preference for nearby endpoints and does not drop traffic. `sessionAffinity: ClientIP` keeps one source address on one Pod until the timeout, which is 10800 seconds by default.

- Read the EndpointSlice to see the resolved target ports.
- `Local` policies never fall back to another node.
- Session affinity uses only the source IP address.
- None of these fields changes the cluster IP.

<!-- astrona:playground:destroy -->
