---
estimated_duration: 40m
---

# Lab: Verify Services Without kube-proxy

Graded lab. **UNTESTED**: the files passed static checks only (`astrona validate`, `bash -n`). The lab has not been run, and the reference solution has not been proven.

The task is in `question.md`; the walkthrough is in `solution.md`.

## Run it

```sh
astrona run -c sections/section-020/module-20/labs/lab-01
astrona submit -c sections/section-020/module-20/labs/lab-01
astrona destroy ats-084-lab-020-02-01
```

## Checks

| Script | What it proves |
| --- | --- |
| `validate-probe-node-created.sh` | The Service probe-node is a NodePort Service on 30081 |
| `validate-cluster-ip-reachable.sh` | shuttle reaches probe through the cluster IP name |
| `validate-node-port-reachable.sh` | shuttle reaches probe through a node address and the node port |
| `validate-report-values.sh` | The report holds the live kube-proxy and agent counts and the cluster IP |
