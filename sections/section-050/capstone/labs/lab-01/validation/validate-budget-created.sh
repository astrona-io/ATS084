#!/usr/bin/env bash
# The PodDisruptionBudget api-pdb allows one unavailable Pod for app=api
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
v="$(kubectl -n starfleet get pdb api-pdb -o jsonpath='{.spec.maxUnavailable}' 2>/dev/null)"
[ "$v" = "1" ] || fail "maxUnavailable is '$v', expected 1"
v="$(kubectl -n starfleet get pdb api-pdb -o jsonpath='{.spec.selector.matchLabels.app}' 2>/dev/null)"
[ "$v" = "api" ] || fail "selector is '$v', expected api"
pass "the budget is correct"
