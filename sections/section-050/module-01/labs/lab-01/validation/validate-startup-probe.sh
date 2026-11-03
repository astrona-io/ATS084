#!/usr/bin/env bash
# The startup probe is HTTP /healthz with period 2 and threshold 30
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
v="$(kubectl -n starfleet get deployment web -o jsonpath='{.spec.template.spec.containers[0].startupProbe.httpGet.path}' 2>/dev/null)"
[ "$v" = "/healthz" ] || fail "path is '$v', expected /healthz"
v="$(kubectl -n starfleet get deployment web -o jsonpath='{.spec.template.spec.containers[0].startupProbe.periodSeconds}' 2>/dev/null)"
[ "$v" = "2" ] || fail "period is '$v', expected 2"
v="$(kubectl -n starfleet get deployment web -o jsonpath='{.spec.template.spec.containers[0].startupProbe.failureThreshold}' 2>/dev/null)"
[ "$v" = "30" ] || fail "failureThreshold is '$v', expected 30"
pass "the startup probe is correct"
