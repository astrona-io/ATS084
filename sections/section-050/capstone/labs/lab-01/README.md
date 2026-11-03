---
estimated_duration: 60m
---

# Lab: Endpoint Availability Capstone

Graded lab. **UNTESTED**: the files passed static checks only (`astrona validate`, `bash -n`). The lab has not been run, and the reference solution has not been proven.

The task is in `question.md`; the walkthrough is in `solution.md`.

## Run it

```sh
astrona run -c sections/section-050/capstone/labs/lab-01
astrona submit -c sections/section-050/capstone/labs/lab-01
astrona destroy ats-084-lab-050-cap
```

## Checks

| Script | What it proves |
| --- | --- |
| `validate-liveness-fixed.sh` | The liveness probe checks /healthz |
| `validate-readiness-added.sh` | The readiness probe is HTTP /readyz with period 5 |
| `validate-graceful-shutdown.sh` | The Pod template has a 40 second grace period and a preStop hook |
| `validate-budget-created.sh` | The PodDisruptionBudget api-pdb allows one unavailable Pod for app=api |
| `validate-rolled-out.sh` | Three updated Pods are ready and the Service returns 200 |
| `validate-report.sh` | The report holds the live endpoint count and allowed disruptions |
