#!/usr/bin/env bash
# Installs Envoy Gateway 1.10.0 and the Gateway API definitions that its chart bundles.
set -euo pipefail
context="${ASTRONA_KUBE_CONTEXT:-kind-astro-ats-084-playground-060-01}"
if [[ "$(kubectl config current-context)" != "$context" ]]; then
  printf 'Refusing to operate on another Kubernetes context\n' >&2
  exit 1
fi
chart_dir="$(mktemp -d)"
trap 'rm -rf "$chart_dir"' EXIT
helm pull oci://docker.io/envoyproxy/gateway-helm --version v1.10.0 --destination "$chart_dir"
python3 - "$chart_dir/gateway-helm-v1.10.0.tgz" <<'CHECKSUM'
import hashlib, sys
assert hashlib.sha256(open(sys.argv[1], 'rb').read()).hexdigest() == '0f72c9050c33dbaab39b865e8cb5ed77f263720b22368eda4ce687077649e659', 'Chart checksum differs'
CHECKSUM
helm install eg "$chart_dir/gateway-helm-v1.10.0.tgz" --namespace envoy-gateway-system --create-namespace --wait --timeout 300s
kubectl wait --namespace envoy-gateway-system --for=condition=Available deployment/envoy-gateway --timeout=300s
kubectl wait --for=condition=Established crd/gatewayclasses.gateway.networking.k8s.io crd/gateways.gateway.networking.k8s.io crd/httproutes.gateway.networking.k8s.io crd/grpcroutes.gateway.networking.k8s.io crd/referencegrants.gateway.networking.k8s.io crd/envoyproxies.gateway.envoyproxy.io --timeout=120s
