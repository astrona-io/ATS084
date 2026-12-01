#!/usr/bin/env bash
# The liveness probe is HTTP /healthz with delay 10 and period 10
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
v="$(kubectl -n starfleet get deployment web -o jsonpath='{.spec.template.spec.containers[0].livenessProbe.httpGet.path}' 2>/dev/null)"
[ "$v" = "/healthz" ] || fail "path is '$v', expected /healthz"
v="$(kubectl -n starfleet get deployment web -o jsonpath='{.spec.template.spec.containers[0].livenessProbe.initialDelaySeconds}' 2>/dev/null)"
[ "$v" = "10" ] || fail "initialDelaySeconds is '$v', expected 10"
v="$(kubectl -n starfleet get deployment web -o jsonpath='{.spec.template.spec.containers[0].livenessProbe.periodSeconds}' 2>/dev/null)"
[ "$v" = "10" ] || fail "periodSeconds is '$v', expected 10"
pass "the liveness probe is correct"
