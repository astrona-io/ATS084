#!/usr/bin/env bash
# The listener http allows routes from all namespaces
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
v="$(kubectl -n starfleet get gateway edge -o jsonpath='{.spec.listeners[0].allowedRoutes.namespaces.from}' 2>/dev/null)"
[ "$v" = "All" ] || fail "allowedRoutes.namespaces.from is '$v', expected All"
pass "the listener allows routes"
