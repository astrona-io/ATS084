#!/usr/bin/env bash
# The probe Pod has a running ephemeral container named inspector with busybox:1.36.1
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
POD="$(kubectl -n starfleet get pod -l app=probe -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)"
[ -n "$POD" ] || fail "no probe Pod found"
img="$(kubectl -n starfleet get pod "$POD" -o jsonpath='{.spec.ephemeralContainers[?(@.name=="inspector")].image}' 2>/dev/null)"
[ "$img" = "busybox:1.36.1" ] || fail "inspector image is '$img'"
run="$(kubectl -n starfleet get pod "$POD" -o jsonpath='{.status.ephemeralContainerStatuses[?(@.name=="inspector")].state.running.startedAt}' 2>/dev/null)"
[ -n "$run" ] || fail "inspector is not running"
pass "inspector is running"
