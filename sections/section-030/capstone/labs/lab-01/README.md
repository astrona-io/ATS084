---
estimated_duration: 60m
---

# Lab: CoreDNS Capstone

Graded lab. **UNTESTED**: the files passed static checks only (`astrona validate`, `bash -n`). The lab has not been run, and the reference solution has not been proven.

The task is in `question.md`; the walkthrough is in `solution.md`.

## Run it

```sh
astrona run -c sections/section-030/capstone/labs/lab-01
astrona submit -c sections/section-030/capstone/labs/lab-01
astrona destroy ats-084-lab-030-cap
```

## Checks

| Script | What it proves |
| --- | --- |
| `validate-headless-repaired.sh` | The Service probe-pods is headless with two ready endpoints |
| `validate-alias-repaired.sh` | drifter reaches probe through the alias |
| `validate-rewrite-works.sh` | shuttle reaches probe through the rewritten name |
| `validate-tuned-pod.sh` | The Pod tuned runs with ndots 1 |
| `validate-coredns-intact.sh` | CoreDNS is ready and keeps the kubernetes and forward plugins |
| `validate-report-values.sh` | The report holds the live domain, DNS Service address and endpoint count |
