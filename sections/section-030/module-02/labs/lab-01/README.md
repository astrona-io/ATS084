---
estimated_duration: 45m
---

# Lab: Rewrite A Name And Tune A Pod

Graded lab. **UNTESTED**: the files passed static checks only (`astrona validate`, `bash -n`). The lab has not been run, and the reference solution has not been proven.

The task is in `question.md`; the walkthrough is in `solution.md`.

## Run it

```sh
astrona run -c sections/section-030/module-02/labs/lab-01
astrona submit -c sections/section-030/module-02/labs/lab-01
astrona destroy ats-084-lab-030-02-01
```

## Checks

| Script | What it proves |
| --- | --- |
| `validate-rewrite-works.sh` | shuttle reaches probe through the rewritten name |
| `validate-stub-zone-present.sh` | The Corefile has a corp.test server block that forwards to 192.0.2.53 |
| `validate-tuned-pod.sh` | The Pod tuned runs with ndots 2 |
| `validate-coredns-intact.sh` | CoreDNS is ready and keeps the kubernetes and forward plugins |
