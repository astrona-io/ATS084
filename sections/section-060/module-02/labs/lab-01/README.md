---
estimated_duration: 40m
---

# Lab: Route By Header And Redirect A Path

Graded lab. **UNTESTED**: the files passed static checks only (`astrona validate`, `bash -n`). The lab has not been run, and the reference solution has not been proven.

The task is in `question.md`; the walkthrough is in `solution.md`.

## Run it

```sh
astrona run -c sections/section-060/module-02/labs/lab-01
astrona submit -c sections/section-060/module-02/labs/lab-01
astrona destroy ats-084-lab-060-02-01
```

## Checks

| Script | What it proves |
| --- | --- |
| `validate-route-attached.sh` | The route is accepted with resolved references |
| `validate-default-backend.sh` | A request without the header returns the body of web-blue |
| `validate-header-match.sh` | A request with x-env canary returns the body of web-green |
| `validate-redirect.sh` | A request for /old returns 301 |
| `validate-report.sh` | The report holds the live Accepted status and the rule count |
