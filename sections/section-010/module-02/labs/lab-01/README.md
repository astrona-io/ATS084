---
estimated_duration: 30m
---

# Lab: Map Named Ports And Pin A Client

Graded lab. **UNTESTED**: the files passed static checks only (`astrona validate`, `bash -n`). The lab has not been run, and the reference solution has not been proven.

The task is in `question.md`; the walkthrough is in `solution.md`.

## Run it

```sh
astrona run -c sections/section-010/module-02/labs/lab-01
astrona submit -c sections/section-010/module-02/labs/lab-01
astrona destroy ats-084-lab-010-02-01
```

## Checks

| Script | What it proves |
| --- | --- |
| `validate-http-port-works.sh` | shuttle reaches probe on port 80 |
| `validate-metrics-port-works.sh` | shuttle reaches the metrics port of probe |
| `validate-target-ports-are-named.sh` | The Service forwards to the named container ports |
| `validate-client-affinity-set.sh` | The Service keeps clients on one Pod for 600 seconds |
| `validate-probe-node-local.sh` | The NodePort Service probe-node uses local endpoints |
