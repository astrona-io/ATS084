#!/usr/bin/env bash
# The Service legacy reaches the legacy backend through a manual EndpointSlice
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
ip="$(kubectl -n outpost get pod legacy-backend -o jsonpath='{.status.podIP}' 2>/dev/null)"
sel="$(kubectl -n starfleet get service legacy -o jsonpath='{.spec.selector}' 2>/dev/null)"
[ -z "$sel" ] || fail "the Service legacy must not have a selector"
addrs="$(kubectl -n starfleet get endpointslices -l kubernetes.io/service-name=legacy -o jsonpath='{.items[*].endpoints[*].addresses[*]}' 2>/dev/null)"
case " $addrs " in *" $ip "*) ;; *) fail "legacy slice addresses '$addrs' do not include $ip";; esac
[ "$(http_code starfleet shuttle http://legacy.starfleet:9898/healthz)" = "200" ] || fail "legacy did not return 200"
pass "legacy is served by a manual EndpointSlice"
