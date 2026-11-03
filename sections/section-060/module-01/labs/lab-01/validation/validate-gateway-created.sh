#!/usr/bin/env bash
# The Gateway edge uses the class eg and an HTTP listener on port 80
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
g="$(kubectl -n starfleet get gateway edge -o jsonpath='{.spec.gatewayClassName} {.spec.listeners[0].protocol} {.spec.listeners[0].port}' 2>/dev/null)"
[ "$g" = "eg HTTP 80" ] || fail "Gateway edge is '$g', expected 'eg HTTP 80'"
pass "the Gateway is correct"
