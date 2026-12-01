<p align="center">
  <a href="https://astrona.io/courses/certified-kubernetes-network-engineer-ckne">
    <img src="https://astrona.io/courses/certified-kubernetes-network-engineer-ckne/domains/ATS084.svg" alt="ATS084: Service Networking and DNS, part of the Certified Kubernetes Network Engineer course on Astrona" width="100%">
  </a>
</p>

# Certified Kubernetes Network Engineer (CKNE) - Service Networking and DNS (ATS084)

Learn how Kubernetes gives a group of pods one stable name and address, and how that traffic reaches the right pod. This course covers the Service Networking and DNS domain of the Certified Kubernetes Network Engineer (CKNE) exam, which is 25% of the score.

You read how each part works, try it in your own playground, and then prove it in a graded lab. Take the course on [Astrona](https://astrona.io/courses/certified-kubernetes-network-engineer-ckne).

## What you will learn

**L4 Services.** Choose a Service type, read its EndpointSlices, map ports, set traffic policies and session affinity, and control how cluster IPs are allocated for IPv4 and IPv6.

- Service Types, Selectors And EndpointSlices
- Ports, Traffic Policies And Session Affinity
- ClusterIP Allocation And Dual-Stack Services

**kube-proxy and CNI alternatives.** Read the iptables, IPVS and nftables rules that kube-proxy writes, and run Services without kube-proxy on Cilium.

- How kube-proxy Implements Services
- CNI Plugins And kube-proxy Replacement

**CoreDNS.** Read the records the cluster DNS serves, follow a lookup from a pod, and change the Corefile and the DNS settings of a pod.

- Cluster DNS Records And Resolution
- Customizing The Corefile And Pod DNS

**Troubleshooting Service traffic.** Find a Service fault in a fixed order, and collect evidence with debug containers and node tools.

- A Method For Service Faults
- Packet And Node-Level Tools

**Pod endpoint availability.** Use probes, endpoint conditions, graceful shutdown and disruption budgets so that a Service only sends traffic to pods that can answer.

- Probes And Endpoint Readiness
- Graceful Termination And Disruption

**Gateway API.** Expose Services through a Gateway and route requests with HTTPRoute and the other route types.

- The Gateway API Resource Model
- Routing With HTTPRoute

## How the course works

- **Reading pages** explain one idea at a time, with real commands and output.
- **Playgrounds** are private, ungraded environments for following along. They run on kind (Kubernetes in Docker).
- **Labs** give you an exam-style task in a fresh environment and grade the result.
- **Knowledge checks** close each section with a short quiz, and a final quiz covers the whole domain.

You start playgrounds and labs with the `astrona` CLI, and work in a browser workspace with a terminal ready to use.

This course is part of the [ATP017 training path](https://github.com/astrona-io/ATP017). Curriculum objectives retain attribution to The Linux Foundation and CNCF; see [CNCF curriculum licensing](https://github.com/cncf/curriculum).

## Contributing

Found a mistake or want to improve something? See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

Created by Astrona.io. Course content is licensed under [CC BY-NC-SA 4.0](LICENSE-CONTENT), and code under [AGPL v3](LICENSE). See [NOTICE](NOTICE) for details.
