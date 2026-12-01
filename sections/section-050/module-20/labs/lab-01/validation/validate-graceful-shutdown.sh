#!/usr/bin/env bash
# The Pod template has a 45 second grace period and a preStop hook
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
v="$(kubectl -n starfleet get deployment web -o jsonpath='{.spec.template.spec.terminationGracePeriodSeconds}' 2>/dev/null)"
[ "$v" = "45" ] || fail "terminationGracePeriodSeconds is '$v', expected 45"
hook="$(kubectl -n starfleet get deployment web -o jsonpath='{.spec.template.spec.containers[0].lifecycle.preStop}' 2>/dev/null)"
[ -n "$hook" ] || fail "no preStop hook on the container"
pass "the shutdown settings are correct"
