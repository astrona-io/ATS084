# Live checks for ats-084-lab-040-01-01. check.py runs this file with its own
# helpers (wants, kubectl, get, command) in scope.
import json

NS, OUTPOST = 'starfleet-084-040-01-01', 'outpost-084-040-01-01'


def ready_endpoints(service):
    """Return (pod name, ports) for every ready endpoint in the Service's EndpointSlices."""
    slices = json.loads(kubectl('-n', NS, 'get', 'endpointslices', '-l', 'kubernetes.io/service-name=' + service, '-o', 'json'))['items']
    found = []
    for item in slices:
        ports = sorted(port.get('port') for port in item.get('ports') or [])
        for endpoint in item.get('endpoints') or []:
            if (endpoint.get('conditions') or {}).get('ready'):
                found.append(((endpoint.get('targetRef') or {}).get('name', ''), ports))
    return found


def http_status(service):
    url = f'http://{service}.{NS}.svc.cluster.local:9898/healthz'
    result = command(['kubectl', '-n', OUTPOST, 'exec', 'drifter', '--', 'curl', '-s', '-m', '5', '-o', '/dev/null', '-w', '%{http_code}', url], success=False)
    return result.stdout.strip() or 'no answer'


def service_works(service, app):
    get('service', service, NS)
    endpoints = ready_endpoints(service)
    assert endpoints, f'The Service {service} has no ready endpoint'
    for name, ports in endpoints:
        assert name.startswith(app + '-'), f'The Service {service} must send traffic only to the {app} pods, not to {name or "an endpoint without a pod"}'
        assert ports == [9898], f'The Service {service} must send traffic to container port 9898, its EndpointSlice lists {ports}'
    status = http_status(service)
    assert status == '200', f'A request from drifter to the Service {service} must return 200, got {status}'


if wants('orders-fixed'):
    service_works('orders', 'orders')
if wants('billing-fixed'):
    service_works('billing', 'billing')
if wants('catalog-fixed'):
    deployment = get('deployment', 'catalog', NS)
    probe = deployment['spec']['template']['spec']['containers'][0].get('readinessProbe') or {}
    assert probe.get('httpGet'), 'Keep an HTTP readiness probe on catalog: repair it, do not remove it'
    status = deployment.get('status', {})
    replicas = deployment['spec'].get('replicas', 1)
    assert status.get('observedGeneration', 0) >= deployment['metadata']['generation'], 'The catalog rollout has not been observed yet'
    assert status.get('readyReplicas', 0) == replicas and status.get('updatedReplicas', 0) == replicas, 'Every catalog pod must be updated and ready'
    service_works('catalog', 'catalog')
