#!/usr/bin/env bash
# The backends use port 9898 with the weights 90 and 10
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
p="$(kubectl -n outpost get httproute catalog -o json 2>/dev/null | python3 -c '
import json, sys
r = json.load(sys.stdin)["spec"]["rules"]
for rule in r:
    refs = rule.get("backendRefs") or []
    if len(refs) == 2:
        print(" ".join("%s:%s:%s" % (b["name"], b["port"], b.get("weight")) for b in refs))
' 2>/dev/null)"
[ "$p" = "catalog-stable:9898:90 catalog-canary:9898:10" ] || fail "backends are '$p', expected 'catalog-stable:9898:90 catalog-canary:9898:10'"
pass "the split is correct"
