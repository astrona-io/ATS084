---
draft: true
exam_objectives:
- Understanding kube-proxy and CNI Alternatives
---
# Understanding kube-proxy and CNI Alternatives

This section explains the component that turns Service objects into packet rules on every node, and the network plugins that can replace it. It covers the kube-proxy modes, the rules that kube-proxy writes, the work of a Container Network Interface (CNI) plugin, and kube-proxy replacement with eBPF.

Each module has a landing page, two reading parts and a summary. The readings use a private playground for hands-on steps. Each module has one graded lab, and the section ends with a capstone lab and a knowledge check.

## Modules

**How kube-proxy Implements Services**

- Explain what kube-proxy watches and what it writes on each node.
- Compare the iptables, IP Virtual Server (IPVS) and nftables modes.
- Read the active mode and the rules for one Service.
- Explain connection tracking and why established connections survive a rule change.

**CNI Plugins And kube-proxy Replacement**

- State what a CNI plugin does and what it does not do.
- Compare common plugins by how they connect Pods and enforce policy.
- Explain how an eBPF datapath can serve Services without kube-proxy.
- Check that kube-proxy replacement is active and that Services still work.

## Labs and quiz

The labs are marked UNTESTED: they passed static checks and have not been run. The capstone lab combines the skills of the section. The quiz has single-choice questions and a pass score of 70 percent.
