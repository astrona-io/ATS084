#!/usr/bin/env bash
# The report names the original cause of each Service
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
expect_equal "shipping-cause" "$(evidence starfleet fault-report shipping-cause)" "target-port"
expect_equal "inventory-cause" "$(evidence starfleet fault-report inventory-cause)" "readiness"
expect_equal "returns-cause" "$(evidence starfleet fault-report returns-cause)" "protocol"
pass "the causes are correct"
