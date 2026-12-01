#!/usr/bin/env bash
# The readiness probe is HTTP /readyz with period 5 and threshold 2
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
v="$(kubectl -n starfleet get deployment web -o jsonpath='{.spec.template.spec.containers[0].readinessProbe.httpGet.path}' 2>/dev/null)"
[ "$v" = "/readyz" ] || fail "path is '$v', expected /readyz"
v="$(kubectl -n starfleet get deployment web -o jsonpath='{.spec.template.spec.containers[0].readinessProbe.periodSeconds}' 2>/dev/null)"
[ "$v" = "5" ] || fail "periodSeconds is '$v', expected 5"
v="$(kubectl -n starfleet get deployment web -o jsonpath='{.spec.template.spec.containers[0].readinessProbe.failureThreshold}' 2>/dev/null)"
[ "$v" = "2" ] || fail "failureThreshold is '$v', expected 2"
pass "the readiness probe is correct"
