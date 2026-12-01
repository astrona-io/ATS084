#!/usr/bin/env bash
# The Service keeps clients on one Pod for 600 seconds
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
a="$(kubectl -n starfleet get service probe -o jsonpath='{.spec.sessionAffinity}' 2>/dev/null)"
t="$(kubectl -n starfleet get service probe -o jsonpath='{.spec.sessionAffinityConfig.clientIP.timeoutSeconds}' 2>/dev/null)"
[ "$a" = "ClientIP" ] || fail "sessionAffinity is '$a'"
[ "$t" = "600" ] || fail "timeoutSeconds is '$t'"
pass "client IP affinity with a timeout of 600 seconds"
