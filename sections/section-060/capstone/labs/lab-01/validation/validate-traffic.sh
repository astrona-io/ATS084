#!/usr/bin/env bash
# A request for catalog.lab.test returns 200
set -uo pipefail
fail() { echo "FAIL: $*"; exit 1; }
pass() { echo "PASS: $*"; exit 0; }
http_code() { kubectl -n "$1" exec "$2" -- curl -s -m 5 -o /dev/null -w '%{http_code}' "$3" 2>/dev/null || true; }
evidence() { kubectl -n "$1" get configmap "$2" -o "jsonpath={.data['$3']}" 2>/dev/null; }
expect_equal() { [ -n "$3" ] || fail "$1: could not read the live value"; [ "$2" = "$3" ] || fail "$1: expected '$3' but found '$2'"; }
edge_host() { kubectl -n envoy-gateway-system get svc -l "gateway.envoyproxy.io/owning-gateway-name=edge,gateway.envoyproxy.io/owning-gateway-namespace=starfleet" -o jsonpath='{.items[0].metadata.name}' 2>/dev/null; }
gw_code() { kubectl -n starfleet exec shuttle -- curl -s -m 5 -o /dev/null -w '%{http_code}' -H "Host: $1" "http://$(edge_host).envoy-gateway-system$2" 2>/dev/null || true; }
gw_body() { kubectl -n starfleet exec shuttle -- curl -s -m 5 -H "Host: $1" "http://$(edge_host).envoy-gateway-system$2" 2>/dev/null || true; }
await_code() { for _ in $(seq 1 20); do [ "$(gw_code "$1" "$2")" = "$3" ] && return 0; sleep 3; done; return 1; }
await_body() { for _ in $(seq 1 20); do gw_body "$1" "$2" | grep -q "$3" && return 0; sleep 3; done; return 1; }
route_cond() { kubectl -n "$1" get httproute "$2" -o "jsonpath={.status.parents[0].conditions[?(@.type==\"$3\")].status}" 2>/dev/null; }
await_cond_unused() { for _ in $(seq 1 20); do [ "$(route_cond "$1" "$2" "$3")" = "True" ] && return 0; sleep 3; done; return 1; }
await_cond() { for _ in $(seq 1 20); do [ "$(kubectl -n outpost get httproute catalog -o "jsonpath={.status.parents[0].conditions[?(@.type==\"$1\")].status}" 2>/dev/null)" = "True" ] && return 0; sleep 3; done; return 1; }
await_code catalog.lab.test / 200 || fail "catalog.lab.test did not return 200"
pass "the route carries traffic"
