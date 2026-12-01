#!/usr/bin/env bash
# The Service forwards to the named container ports
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
t1="$(kubectl -n starfleet get service probe -o jsonpath='{.spec.ports[?(@.port==80)].targetPort}' 2>/dev/null)"
t2="$(kubectl -n starfleet get service probe -o jsonpath='{.spec.ports[?(@.port==9797)].targetPort}' 2>/dev/null)"
[ "$t1" = "http" ] || fail "targetPort of port 80 is '$t1'"
[ "$t2" = "metrics" ] || fail "targetPort of port 9797 is '$t2'"
pass "targetPort values are the container port names"
