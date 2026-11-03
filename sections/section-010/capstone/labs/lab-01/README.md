---
estimated_duration: 60m
---

# Lab: Services Capstone

Graded lab. **UNTESTED**: the files passed static checks only (`astrona validate`, `bash -n`). The lab has not been run, and the reference solution has not been proven.

The task is in `question.md`; the walkthrough is in `solution.md`.

## Run it

```sh
astrona run -c sections/section-010/capstone/labs/lab-01
astrona submit -c sections/section-010/capstone/labs/lab-01
astrona destroy ats-084-lab-010-cap
```

## Checks

| Script | What it proves |
| --- | --- |
| `validate-probe-repaired.sh` | The Service probe forwards port 80 to both Pods |
| `validate-legacy-slice-works.sh` | The Service legacy reaches the legacy backend through a manual EndpointSlice |
| `validate-probe-node-settings.sh` | The Service probe-node is a NodePort Service with Local policy on 30080 |
| `validate-report-cluster-ip.sh` | The report holds the live cluster IP of probe |
| `validate-report-endpoint-count.sh` | The report holds the live number of ready probe endpoints |
