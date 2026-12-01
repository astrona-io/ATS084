#!/usr/bin/env bash
# shuttle reaches probe through the rewritten name
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
ok=0
for _ in $(seq 1 30); do
  if [ "$(http_code starfleet shuttle http://status.lab.test:9898/healthz)" = "200" ]; then ok=1; break; fi
  sleep 4
done
[ "$ok" = "1" ] || fail "status.lab.test did not resolve to probe within 2 minutes"
pass "the rewrite works"
