# Troubleshooting Service Network Traffic

A client pod sends a request to a Service and gets no answer. The cause can sit in many places: the name, the Service object, its EndpointSlices, the pods behind it, the port numbers, the protocol, the rules that kube-proxy writes on each node, or a NetworkPolicy that drops the packets. Guessing wastes time, and changing several things at once hides the real cause.

This section teaches a fixed method instead. You check the stages of a Service call in order, from the cheapest and most common cause to the rarest. The first stage that fails is the cause, and the error the client reports already tells you where to start. A refused connection, a timeout and a name that does not resolve point to different stages.

## What you will learn

The section moves from the Kubernetes objects down to the packets on a node. It starts with the order of checks, what the EndpointSlice of a Service and its endpoint conditions tell you, how to test DNS from a pod, and the faults that break Services most often, each with the symptom it causes.

It then goes below `kubectl get`. You add ephemeral debug containers to running pods and start debug pods on nodes with `kubectl debug`. From there you read sockets, routes and packets with `ss`, `ip route`, `tcpdump` and `conntrack`, and the rules kube-proxy writes with `iptables-save` and `nft list ruleset`. The section ends with two surprises that make a Service fail on some nodes or for some clients only: hairpin traffic and the `Local` traffic policies.

## How this section works

Each module has its own playground: a private kind cluster that runs Kubernetes v1.37. Start it from the first page of the module and keep it running while you read, because the pages have commands to try. When a page teaches a skill you can be graded on, a lab follows it. A capstone lab at the end combines the skills, and a short knowledge check closes the section.

## By the end of this section

You will be able to:

- walk a failing Service call through the order of checks and name the first stage that fails;
- read an EndpointSlice and tell an empty slice, an endpoint that is not ready and a missing port apart;
- match a refused connection, a timeout and a name error to their likely causes;
- add an ephemeral container to a running pod and start a debug pod on a node;
- read listening sockets, routes, captured packets and the kube-proxy rules for a cluster IP;
- explain why `externalTrafficPolicy: Local` and hairpin traffic can make a Service fail on some nodes only.
