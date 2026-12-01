# Understanding kube-proxy and CNI Alternatives

A Service gives a group of pods one stable address, but no network device owns that address. Something on every node must catch a connection to the Service address and send it to one of the pods behind it. On most clusters that job belongs to kube-proxy, a small program that runs on each node and writes packet rules into the Linux kernel.

This section explains how kube-proxy does that work. You read the rules it writes in the iptables, IP Virtual Server (IPVS) and nftables modes, learn which mode a cluster runs and how to change it, and follow one Service from the API object down to the kernel rules and the connection tracking table.

kube-proxy is not the only way to serve Services. A network plugin, the Container Network Interface (CNI) plugin that gives each pod its address, can bring its own datapath. Cilium is such a plugin: its eBPF programs serve every Service, and the cluster runs with no kube-proxy at all. eBPF is a Linux kernel feature that runs small, verified programs at hooks inside the kernel. You compare common plugins, build a cluster without kube-proxy and prove that its Services still work.

Every page comes with a private playground, a cluster that you start for yourself and can change freely. Graded labs follow the readings they practise, and a capstone lab and a knowledge check close the section.
