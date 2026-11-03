---
draft: true
exam_objectives:
- Configuring L4 Services
---
# Summary

A Service gives a changing set of Pods one stable address. The default type, ClusterIP, allocates a virtual IP address from the Service range. No interface owns that address. Rules on every node match the address and port of a connection and rewrite the destination to the address of one Pod.

## What you learned

NodePort adds a port on every node, LoadBalancer adds a request for an external load balancer, ExternalName answers with a DNS alias and uses no proxy rules, and a headless Service has no virtual IP and lets DNS return the Pod addresses. The types build on each other, so one LoadBalancer Service also has a node port and a cluster IP.

The selector of a Service is matched against Pod labels in the same namespace. The EndpointSlice controller turns the matches into EndpointSlice objects, which are small, labelled with the name of the Service and limited to 100 endpoints by default. The node components read those slices to write the rules. A selector that matches nothing is valid and gives an empty slice, so the first check for a Service that does not answer is its EndpointSlice. A Service without a selector needs an EndpointSlice that you create yourself, with the label that names the Service.

- The cluster IP is virtual and allocated by the API server.
- Packet rules on each node perform the destination translation.
- The endpoints come from EndpointSlices, not from the Service object.
- A wrong selector gives an empty list and a Service that does not answer.
- Services without a selector use manually created EndpointSlices.

<!-- astrona:playground:destroy -->
