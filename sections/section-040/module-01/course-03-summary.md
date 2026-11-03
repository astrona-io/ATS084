---
draft: true
exam_objectives:
- Troubleshooting Service Network Traffic
---
# Summary

A Service call works when the name resolves, the Service selects ready Pods, the ports and protocol line up and packets can travel from the client to the Pod. Checking these in order finds the first failing stage and removes the need to look further.

## What you learned

The client error text narrows the search: an unresolved name points to DNS or to the namespace, a refused connection points to the port or the listener, and a timeout points to missing endpoints, protocol, policy or the node path. The EndpointSlice is the key evidence. Empty endpoints mean the selector does not match or the Pods are not ready, and the `Events` of the Pods show readiness probe failures.

A direct call to a Pod address splits the problem: if it works, the Service definition is wrong, and if it fails, the application or the network path is the problem.

- Compare the selector of the Service with the labels of the Pods, not of the Deployment.
- A `Running` Pod is not necessarily `Ready`.
- `targetPort` defaults to `port`, which is often wrong.
- Change one thing at a time and test again.

<!-- astrona:playground:destroy -->
