---
draft: true
exam_objectives:
- Troubleshooting Service Network Traffic
---
# Troubleshooting Service Network Traffic

This section explains how to find out why a call to a Service fails. It gives a fixed order of checks, from the Service object down to the packets on a node, a catalog of the faults that occur most often, and the tools that show what a Pod or a node really does.

Each module has a landing page, two reading parts and a summary. The readings use a private playground for hands-on steps. Each module has one graded lab, and the section ends with a capstone lab and a knowledge check.

## Modules

**A Method For Service Faults**

- Follow one order of checks from the symptom to the cause.
- Read Services, EndpointSlices and Pod readiness with `kubectl`.
- Recognize the selector, port, readiness, protocol and namespace faults by their symptoms.
- Tell a name problem from a connection problem.

**Packet And Node-Level Tools**

- Attach an ephemeral debug container to a running Pod.
- Debug a node with a Pod that mounts the node file system.
- Read connections, listeners, routes and rules from inside a Pod and on a node.
- Choose the tool that matches the layer under suspicion.

## Labs and quiz

The labs are marked UNTESTED: they passed static checks and have not been run. The capstone lab combines the skills of the section. The quiz has single-choice questions and a pass score of 70 percent.
