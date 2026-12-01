---
estimated_duration: 40m
---

# Lab: Find And Fix Three Service Faults

Graded lab. **UNTESTED**: the files passed static checks only (`astrona validate`, `bash -n`). The lab has not been run, and the reference solution has not been proven.

The task is in `question.md`; the walkthrough is in `solution.md`.

## Run it

```sh
astrona run -c sections/section-040/module-10/labs/lab-01
astrona submit -c sections/section-040/module-10/labs/lab-01
astrona destroy ats-084-lab-040-01-01
```

## Checks

| Script | What it proves |
| --- | --- |
| `validate-orders-fixed.sh` | The Service orders has a ready endpoint and returns 200 |
| `validate-billing-fixed.sh` | The Service billing has a ready endpoint and returns 200 |
| `validate-catalog-fixed.sh` | The Service catalog has a ready endpoint and returns 200 |
| `validate-fault-report.sh` | The report names the original cause of each Service |
