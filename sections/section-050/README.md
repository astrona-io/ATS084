---
draft: true
exam_objectives:
- Configuring Pod Endpoint Availability
---
# Configuring Pod Endpoint Availability

This section explains when a Pod receives Service traffic and when it stops receiving it. It covers the three kinds of probes, how readiness feeds the EndpointSlices of a Service, what happens in the seconds between a delete and the end of a Pod, and the limits that keep a Service available during a rollout or a node drain.

Each module has a landing page, two reading parts and a summary. The readings use a private playground for hands-on steps. Each module has one graded lab, and the section ends with a capstone lab and a knowledge check.

## Modules

**Probes And Endpoint Readiness**

- Explain the job of the startup, liveness and readiness probes.
- Choose a probe mechanism and set its timing fields.
- Explain how readiness changes the EndpointSlices of a Service.
- Avoid the probe settings that cause restarts or empty endpoints.

**Graceful Termination And Disruption**

- Follow the sequence from a delete request to the end of a Pod.
- Use a `preStop` hook and the grace period to avoid dropped requests.
- Explain terminating endpoints and how kube-proxy treats them.
- Use rollout settings and a PodDisruptionBudget to keep a Service available.

## Labs and quiz

The labs are marked UNTESTED: they passed static checks and have not been run. The capstone lab combines the skills of the section. The quiz has single-choice questions and a pass score of 70 percent.
