#!/usr/bin/env bash
# The evidence holds the port that the application listens on
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
POD="$(kubectl -n starfleet get pod -l app=probe -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)"
live="$(kubectl -n starfleet get pod "$POD" -o jsonpath='{.spec.containers[0].ports[0].containerPort}' 2>/dev/null)"
expect_equal "listening-port" "$(evidence starfleet evidence listening-port)" "$live"
pass "the port matches"
