---
estimated_duration: 40m
---

# Lab: Make A Deployment Safe To Disrupt

Graded lab. **UNTESTED**: the files passed static checks only (`astrona validate`, `bash -n`). The lab has not been run, and the reference solution has not been proven.

The task is in `question.md`; the walkthrough is in `solution.md`.

## Run it

```sh
astrona run -c sections/section-050/module-20/labs/lab-01
astrona submit -c sections/section-050/module-20/labs/lab-01
astrona destroy ats-084-lab-050-02-01
```

## Checks

| Script | What it proves |
| --- | --- |
| `validate-rollout-strategy.sh` | The Deployment uses maxUnavailable 0 and maxSurge 1 |
| `validate-graceful-shutdown.sh` | The Pod template has a 45 second grace period and a preStop hook |
| `validate-budget-created.sh` | The PodDisruptionBudget web-pdb requires 2 available Pods for app=web |
| `validate-rolled-out.sh` | Three updated Pods are ready and the Service returns 200 |
| `validate-report.sh` | The report holds the live grace period and allowed disruptions |
