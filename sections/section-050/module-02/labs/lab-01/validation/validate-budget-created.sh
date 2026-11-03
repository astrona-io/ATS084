#!/usr/bin/env bash
# The PodDisruptionBudget web-pdb requires 2 available Pods for app=web
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
v="$(kubectl -n starfleet get pdb web-pdb -o jsonpath='{.spec.minAvailable}' 2>/dev/null)"
[ "$v" = "2" ] || fail "minAvailable is '$v', expected 2"
v="$(kubectl -n starfleet get pdb web-pdb -o jsonpath='{.spec.selector.matchLabels.app}' 2>/dev/null)"
[ "$v" = "web" ] || fail "selector is '$v', expected web"
pass "the budget is correct"
