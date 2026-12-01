# Configuring L4 Services

Pods come and go, and every new pod gets a new IP address. A Kubernetes Service gives a set of pods one stable name and one stable address at Layer 4 (L4) of the network model, the transport layer, where a connection is identified by IP address, protocol and port. This section teaches how to build Services, how Kubernetes finds the pods behind them, and how to steer each connection to the right pod.

You start with the Service types and what each one creates: the virtual cluster IP that kube-proxy turns into a pod address, node ports, load balancers with their class, external addresses, ExternalName aliases and headless Services. From there you follow a selector into the EndpointSlices that list the real pod addresses, and you write an EndpointSlice by hand for a backend that a selector cannot reach.

Next, you map Service ports to container ports, including named ports, Services with several ports and the supported protocols. You then narrow where a connection goes: to a pod on the same node with the traffic policies, to the same pod for one client with session affinity, and to a pod in the client's own zone or node with topology-aware routing.

The section ends with how the API server allocates cluster IP addresses from the Service range, and how a Service gets IPv4 and IPv6 addresses in a dual-stack cluster. Each topic has a playground to try the commands in, graded labs that read like exam tasks, a capstone lab that combines the skills, and a knowledge check.

By the end of the section, you can create the right Service for a workload, explain which component turns a Service address into a pod address, and find out from the Service and its EndpointSlices why a connection does or does not reach a pod.
