---
estimated_duration: 35m
---

# Lab: Collect Evidence With A Debug Container

Graded lab. **UNTESTED**: the files passed static checks only (`astrona validate`, `bash -n`). The lab has not been run, and the reference solution has not been proven.

The task is in `question.md`; the walkthrough is in `solution.md`.

## Run it

```sh
astrona run -c sections/section-040/module-02/labs/lab-01
astrona submit -c sections/section-040/module-02/labs/lab-01
astrona destroy ats-084-lab-040-02-01
```

## Checks

| Script | What it proves |
| --- | --- |
| `validate-inspector-running.sh` | The probe Pod has a running ephemeral container named inspector with busybox:1.36.1 |
| `validate-evidence-pod.sh` | The evidence holds the live Pod name, address and node |
| `validate-evidence-port.sh` | The evidence holds the port that the application listens on |
