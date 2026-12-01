# Summary

A request to a Service works only when the name resolves, the Service selects ready pods, the ports and the protocol line up, and a packet can travel from the client to the pod. Checking these stages in a fixed order finds the first one that fails, and that stage is the cause. Always reproduce the failure from a pod with a time limit, because a request from your own computer takes another path.

The error text of the client narrows the search before you run any other command. `Could not resolve host` points to the name, the namespace or DNS. A refused connection means something answered at once: in iptables mode, kube-proxy rejects connections to a Service port without a usable endpoint, and a pod's kernel resets a connection to a port where nothing listens. A timeout means nothing answered: a protocol mismatch, a NetworkPolicy or a fault on the node.

The EndpointSlice is the key evidence. An empty slice means the selector matches no pod, or the Service has no selector. Endpoints with `ready: false` belong to pods that fail their readiness probe. An endpoint without a port means a named target port the pods do not have, and a wrong number in the `PORTS` column means a wrong numeric target port. The `ready` condition is `serving` and not `terminating`, and a slice written by hand needs the `kubernetes.io/service-name` label and is never updated by the controller.

DNS has its own checks. The full name skips the search list, the short name uses it, and a query to the `kube-dns` Service address skips the pod's resolver file. A short name works only from the namespace of the Service.

- Compare the selector with the labels of the pods, not of the Deployment.
- A `Running` pod is not always `Ready`.
- `targetPort` defaults to `port`.
- A merge patch merges maps; it does not replace the whole selector.
- Prove a repair with the same request from the same client pod.

<!-- astrona:playground:destroy -->
