---
draft: true
exam_objectives:
- Managing Traffic with the Gateway API (Gateway, HTTPRoutes)
---
# Summary

An HTTPRoute is a list of rules. Each rule has matches, filters and backends, and the controller reports the result for each parent Gateway in the status of the route.

## What you learned

A match combines path, header, query parameter and method conditions. When several rules fit a request, an exact path beats a prefix, a longer prefix beats a shorter one, a method beats none, and more header and query conditions beat fewer. Ties go to the older route and then to the alphabetical order of the name.

Filters change a request or end it. `RequestRedirect` answers directly, `URLRewrite` changes the path or host that the backend sees, the header modifiers set or remove headers, and `RequestMirror` copies a request. Backends are chosen by weight, and the port in a reference is the Service port.

The status tells why traffic fails. `Accepted` covers attachment, with the reasons `NotAllowedByListeners`, `NoMatchingListenerHostname` and `NoMatchingParent`. `ResolvedRefs` covers backends, with `BackendNotFound` and `RefNotPermitted`.

- Read the Gateway first and the route second, then the Service endpoints.
- Send test requests with the Host header that the route expects.
- Roll out a new version with a small weight and raise it in steps.
- Read the status after every change and before you test.

<!-- astrona:playground:destroy -->
