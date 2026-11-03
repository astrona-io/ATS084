#!/usr/bin/env bash
# The report holds the live Accepted status and the rule count
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
expect_equal "accepted" "$(evidence starfleet route-report accepted)" "$(kubectl -n starfleet get httproute web -o jsonpath='{.status.parents[0].conditions[?(@.type=="Accepted")].status}' 2>/dev/null)"
n="$(kubectl -n starfleet get httproute web -o json 2>/dev/null | python3 -c 'import json,sys; print(len(json.load(sys.stdin)["spec"]["rules"]))' 2>/dev/null)"
expect_equal "rules" "$(evidence starfleet route-report rules)" "$n"
pass "the report matches"
