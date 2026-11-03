#!/usr/bin/env bash
# The HTTPRoute web names the Gateway, the host and the Service web
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
r="$(kubectl -n starfleet get httproute web -o jsonpath='{.spec.parentRefs[0].name} {.spec.hostnames[0]} {.spec.rules[0].backendRefs[0].name} {.spec.rules[0].backendRefs[0].port}' 2>/dev/null)"
[ "$r" = "edge web.lab.test web 9898" ] || fail "route is '$r', expected 'edge web.lab.test web 9898'"
pass "the route is correct"
