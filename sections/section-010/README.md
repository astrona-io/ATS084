---
draft: true
exam_objectives:
- Configuring L4 Services
---
# Configuring L4 Services

This section explains how Kubernetes exposes a set of Pods at one stable address on Layer 4 (L4) of the network model, that is, by IP address, protocol and port. It covers the Service types, the way a selector produces EndpointSlices, how ports and protocols are mapped, and the traffic policies and session affinity that change where a connection goes.

Each module has a landing page, two reading parts and a summary. The readings use a private playground for hands-on steps. Each module has one graded lab, and the section ends with a capstone lab and a knowledge check.

## Modules

**Service Types, Selectors And EndpointSlices**

- Name the five Service types and say what each one creates.
- Explain why a ClusterIP is a virtual address that no network interface owns.
- Explain how a selector becomes EndpointSlices, and what a Service without a selector needs.
- Read the Service and EndpointSlice objects to find out which Pods receive traffic.

**Ports, Traffic Policies And Session Affinity**

- Map `port`, `targetPort` and `nodePort`, including named ports and multi-port Services.
- Choose the right protocol for TCP, UDP and SCTP traffic.
- Explain `externalTrafficPolicy`, `internalTrafficPolicy` and `trafficDistribution`.
- Configure client IP session affinity and say what it does not guarantee.

## Labs and quiz

The labs are marked UNTESTED: they passed static checks and have not been run. The capstone lab combines the skills of the section. The quiz has single-choice questions and a pass score of 70 percent.
