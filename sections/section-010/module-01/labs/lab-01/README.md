---
estimated_duration: 30m
---

# Lab: Repair And Expose The Probe Service

Graded lab. **UNTESTED**: the files passed static checks only (`astrona validate`, `bash -n`). The lab has not been run, and the reference solution has not been proven.

The task is in `question.md`; the walkthrough is in `solution.md`.

## Run it

```sh
astrona run -c sections/section-010/module-01/labs/lab-01
astrona submit -c sections/section-010/module-01/labs/lab-01
astrona destroy ats-084-lab-010-01-01
```

## Checks

| Script | What it proves |
| --- | --- |
| `validate-probe-has-two-endpoints.sh` | The Service probe has two ready endpoint addresses |
| `validate-shuttle-reaches-probe.sh` | shuttle reaches probe through the Service name |
| `validate-probe-node-is-nodeport.sh` | The Service probe-node is a NodePort Service on 30080 |
| `validate-probe-direct-is-headless.sh` | The Service probe-direct is headless and selects the probe Pods |
