---
estimated_duration: 35m
---

# Lab: Publish A Service Through A Gateway

Graded lab. **UNTESTED**: the files passed static checks only (`astrona validate`, `bash -n`). The lab has not been run, and the reference solution has not been proven.

The task is in `question.md`; the walkthrough is in `solution.md`.

## Run it

```sh
astrona run -c sections/section-060/module-10/labs/lab-01
astrona submit -c sections/section-060/module-10/labs/lab-01
astrona destroy ats-084-lab-060-01-01
```

## Checks

| Script | What it proves |
| --- | --- |
| `validate-gateway-created.sh` | The Gateway edge uses the class eg and an HTTP listener on port 80 |
| `validate-gateway-accepted.sh` | The controller accepts the Gateway edge |
| `validate-route-created.sh` | The HTTPRoute web names the Gateway, the host and the Service web |
| `validate-route-accepted.sh` | The route is attached with resolved references |
| `validate-traffic.sh` | A request for web.lab.test returns 200 |
| `validate-report.sh` | The report holds the live controller name and Accepted status |
