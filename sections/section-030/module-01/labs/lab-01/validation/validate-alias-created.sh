#!/usr/bin/env bash
# The Service probe-alias is an ExternalName Service for probe
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
type="$(kubectl -n outpost get service probe-alias -o jsonpath='{.spec.type}' 2>/dev/null)"
target="$(kubectl -n outpost get service probe-alias -o jsonpath='{.spec.externalName}' 2>/dev/null)"
[ "$type" = "ExternalName" ] || fail "type is '$type'"
[ "$target" = "probe.starfleet.svc.cluster.local" ] || fail "externalName is '$target'"
pass "probe-alias points to probe"
