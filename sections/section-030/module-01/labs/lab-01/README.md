---
estimated_duration: 35m
---

# Lab: Publish Headless And Alias Records

Graded lab. **UNTESTED**: the files passed static checks only (`astrona validate`, `bash -n`). The lab has not been run, and the reference solution has not been proven.

The task is in `question.md`; the walkthrough is in `solution.md`.

## Run it

```sh
astrona run -c sections/section-030/module-01/labs/lab-01
astrona submit -c sections/section-030/module-01/labs/lab-01
astrona destroy ats-084-lab-030-01-01
```

## Checks

| Script | What it proves |
| --- | --- |
| `validate-headless-created.sh` | The Service probe-pods is headless and has two ready endpoints |
| `validate-alias-created.sh` | The Service probe-alias is an ExternalName Service for probe |
| `validate-alias-resolves.sh` | drifter reaches probe through the alias |
| `validate-report-domain-and-search.sh` | The report holds the live cluster domain and first search entry |
| `validate-report-dns-ip.sh` | The report holds the live cluster IP of kube-dns |
