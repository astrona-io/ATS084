# Customizing coreDNS for Services

Almost every call between workloads in a Kubernetes cluster starts with a name. A client pod does not know the address of a Service, so it asks the Domain Name System (DNS), the service that turns names into addresses. In a cluster, that DNS server is CoreDNS. It runs as a normal Deployment in the `kube-system` namespace and answers from the Services and pods that it reads from the Kubernetes API server.

This section explains that path from both ends. On the client side, you learn which names Kubernetes publishes for Services and pods, what the kubelet writes into the resolver file of each pod, and why a short name such as `probe` works in one namespace and fails in another. On the server side, you learn how CoreDNS reads its configuration file, the Corefile, and how you change it safely: a rewrite rule for an old name, a separate DNS server for one company domain, and fixed host entries.

DNS settings also exist for each pod. A pod can choose a DNS policy, add its own nameservers and search domains, or lower the number of extra queries that its resolver sends. You learn when each of these settings helps and when it quietly breaks Service names.

The work is hands-on. You read the real resolver file of a pod, call Services by short and full names, and change the live Corefile of a cluster. The labs then ask you to publish DNS names, edit CoreDNS without breaking it, and repair a cluster where several of these settings are wrong.
