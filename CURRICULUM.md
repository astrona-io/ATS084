# Curriculum And Authoring Plan

Exam: Certified Kubernetes Network Engineer (CKNE). Domain: Service Networking and DNS (25%).
Source: [official curriculum](https://training.linuxfoundation.org/kubernetes-network-engineer-program/), checked 2026-10-10.
Objectives are attributed to The Linux Foundation and CNCF.

Under development; curriculum is provisional.

| Section | Official objective | Authoring status |
| --- | --- | --- |
| 010 | Configuring L4 Services | Built, untested |
| 020 | Understanding kube-proxy and CNI Alternatives | Built, untested |
| 030 | Customizing coreDNS for Services | Built, untested |
| 040 | Troubleshooting Service Network Traffic | Built, untested |
| 050 | Configuring Pod Endpoint Availability | Built, untested |
| 060 | Managing Traffic with the Gateway API (Gateway, HTTPRoutes) | Built, untested |

Build status (2026-11-03): every section has two modules (landing page, two parts, summary, playground, graded lab), a capstone lab and a quiz. The domain has a final quiz. All labs and playgrounds are UNTESTED: they passed static checks only.

Still open before publication:

- Recheck the curriculum, because the exam is under development.
- Run every lab and its reference solution, and record real tool versions.
- Review the pages and remove `draft: true` after review.
- Publish the course only after the maintainer approves the completed content.
