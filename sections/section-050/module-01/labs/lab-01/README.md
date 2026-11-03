---
estimated_duration: 35m
---

# Lab: Add Probes To A Deployment

Graded lab. **UNTESTED**: the files passed static checks only (`astrona validate`, `bash -n`). The lab has not been run, and the reference solution has not been proven.

The task is in `question.md`; the walkthrough is in `solution.md`.

## Run it

```sh
astrona run -c sections/section-050/module-01/labs/lab-01
astrona submit -c sections/section-050/module-01/labs/lab-01
astrona destroy ats-084-lab-050-01-01
```

## Checks

| Script | What it proves |
| --- | --- |
| `validate-startup-probe.sh` | The startup probe is HTTP /healthz with period 2 and threshold 30 |
| `validate-liveness-probe.sh` | The liveness probe is HTTP /healthz with delay 10 and period 10 |
| `validate-readiness-probe.sh` | The readiness probe is HTTP /readyz with period 5 and threshold 2 |
| `validate-rolled-out.sh` | Two updated Pods are ready and the Service returns 200 |
| `validate-report.sh` | The report holds the live endpoint count and readiness path |
