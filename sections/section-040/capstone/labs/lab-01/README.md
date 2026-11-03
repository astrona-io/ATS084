---
estimated_duration: 60m
---

# Lab: Service Troubleshooting Capstone

Graded lab. **UNTESTED**: the files passed static checks only (`astrona validate`, `bash -n`). The lab has not been run, and the reference solution has not been proven.

The task is in `question.md`; the walkthrough is in `solution.md`.

## Run it

```sh
astrona run -c sections/section-040/capstone/labs/lab-01
astrona submit -c sections/section-040/capstone/labs/lab-01
astrona destroy ats-084-lab-040-cap
```

## Checks

| Script | What it proves |
| --- | --- |
| `validate-shipping-fixed.sh` | The Service shipping has a ready endpoint and returns 200 |
| `validate-inventory-fixed.sh` | The Service inventory has a ready endpoint and returns 200 |
| `validate-returns-fixed.sh` | The Service returns has a ready endpoint and returns 200 |
| `validate-fault-report.sh` | The report names the original cause of each Service |
