---
estimated_duration: 60m
---

# Lab: kube-proxy And Cilium Capstone

Graded lab. **UNTESTED**: the files passed static checks only (`astrona validate`, `bash -n`). The lab has not been run, and the reference solution has not been proven.

The task is in `question.md`; the walkthrough is in `solution.md`.

## Run it

```sh
astrona run -c sections/section-020/capstone/labs/lab-01
astrona submit -c sections/section-020/capstone/labs/lab-01
astrona destroy ats-084-lab-020-cap
```

## Checks

| Script | What it proves |
| --- | --- |
| `validate-probe-repaired.sh` | The Service probe forwards port 80 to both Pods |
| `validate-probe-node-settings.sh` | The Service probe-node is a NodePort Service on 30082 with Local policy |
| `validate-report-proxy-and-agents.sh` | The report holds the live kube-proxy Pod count and ready agent count |
| `validate-report-probe.sh` | The report holds the live cluster IP and endpoint count of probe |
