---
draft: true
exam_objectives:
- Customizing coreDNS for Services
---
# Customizing coreDNS for Services

This section explains how a Pod turns a Service name into an address and how you change that behavior. It covers the Domain Name System (DNS) records that Kubernetes creates, the search path that a Pod uses to expand short names, the CoreDNS configuration file that is called the Corefile, and the per-Pod DNS settings.

Each module has a landing page, two reading parts and a summary. The readings use a private playground for hands-on steps. Each module has one graded lab, and the section ends with a capstone lab and a knowledge check.

## Modules

**Cluster DNS Records And Resolution**

- Name the records that Kubernetes creates for ClusterIP, headless and ExternalName Services and for Pods.
- Explain what a Pod finds in `/etc/resolv.conf` and why a short name works.
- Explain the search list, the `ndots` option and the extra queries that they cause.
- Explain how CoreDNS answers cluster names and forwards other names.

**Customizing The Corefile And Pod DNS**

- Read the Corefile and name the job of each common plugin.
- Add a rewrite rule, a stub zone and a forwarder, and understand how a change is reloaded.
- Choose a DNS policy for a Pod and set `dnsConfig` fields.
- Tune `ndots` and the number of CoreDNS replicas.

## Labs and quiz

The labs are marked UNTESTED: they passed static checks and have not been run. The capstone lab combines the skills of the section. The quiz has single-choice questions and a pass score of 70 percent.
