# Summary

A Service gives a changing set of pods one stable name and address. The default type, ClusterIP, gets a virtual IP address that the API server allocates from the Service range. No network interface owns that address. kube-proxy on every node writes rules that match the address and port of a connection and rewrite the destination to the address of one pod.

The other types build on ClusterIP. NodePort adds a port from 30000 to 32767 on every node. LoadBalancer adds a request for an external load balancer, which a controller outside the core of Kubernetes fulfils; `loadBalancerClass` chooses that controller, and a Service whose class no controller handles stays pending. `externalIPs` makes kube-proxy accept extra addresses that the administrator routes to the nodes, which is a risk that the `DenyServiceExternalIPs` admission plugin can block. ExternalName answers with a DNS alias and uses no kube-proxy rules. A headless Service has no virtual IP, and the DNS returns the pod addresses instead.

The EndpointSlice controller matches the selector of a Service against the pod labels in the same namespace and writes the matches into EndpointSlices. Each endpoint carries the conditions `ready`, `serving` and `terminating`, and kube-proxy sends new connections to ready endpoints. A selector that matches nothing is valid and gives an empty slice, so the slice is the first thing to read when a Service does not answer. `publishNotReadyAddresses` publishes pods as ready before their probe passes, which helps peer discovery on a headless Service.

A Service without a selector gets no slice from the controller. You write the slice yourself, with the label `kubernetes.io/service-name` that links it to the Service, a port name that matches the Service, and an `endpointslice.kubernetes.io/managed-by` value of your own.

- The cluster IP is virtual; kube-proxy rules on each node do the translation.
- The endpoints live in EndpointSlices, not in the Service object.
- A wrong selector gives an empty slice and a Service that does not answer.
- Manual EndpointSlices reach backends that a selector cannot find.

<!-- astrona:playground:destroy -->
