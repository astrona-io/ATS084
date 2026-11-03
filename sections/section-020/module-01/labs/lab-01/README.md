---
estimated_duration: 30m
---

# Lab: Record The kube-proxy State

Graded lab. **UNTESTED**: the files passed static checks only (`astrona validate`, `bash -n`). The lab has not been run, and the reference solution has not been proven.

The task is in `question.md`; the walkthrough is in `solution.md`.

## Run it

```sh
astrona run -c sections/section-020/module-01/labs/lab-01
astrona submit -c sections/section-020/module-01/labs/lab-01
astrona destroy ats-084-lab-020-01-01
```

## Checks

| Script | What it proves |
| --- | --- |
| `validate-proxy-mode-recorded.sh` | The report holds the live kube-proxy mode |
| `validate-proxy-pods-recorded.sh` | The report holds the live number of ready kube-proxy Pods |
| `validate-probe-cluster-ip-recorded.sh` | The report holds the live cluster IP of probe |
| `validate-probe-endpoints-recorded.sh` | The report holds the live number of ready probe endpoints |
