# Live checks for ats-084-lab-040-cap. check.py runs this file with its own
# helpers (wants, kubectl, get, command) in scope.
import json

NS, OUTPOST = 'starfleet-084-040-cap', 'outpost-084-040-cap'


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
    endpoints = ready_endpoints(service)
    assert endpoints, f'The Service {service} has no ready endpoint'
    for name, ports in endpoints:
        assert name.startswith(app + '-'), f'The Service {service} must send traffic only to the {app} pods, not to {name or "an endpoint without a pod"}'
        assert ports == [9898], f'The Service {service} must send traffic to container port 9898, its EndpointSlice lists {ports}'
    status = http_status(service)
    assert status == '200', f'A request from drifter to the Service {service} must return 200, got {status}'


def service_port(service):
    ports = get('service', service, NS)['spec'].get('ports') or []
    assert len(ports) == 1 and ports[0].get('port') == 9898, f'The Service {service} must keep exactly one port, 9898'
    return ports[0]


if wants('shipping-fixed'):
    service_port('shipping')
    service_works('shipping', 'shipping')
if wants('inventory-fixed'):
    deployment = get('deployment', 'inventory', NS)
    probe = deployment['spec']['template']['spec']['containers'][0].get('readinessProbe') or {}
    assert (probe.get('httpGet') or {}).get('port') in (9898, 'http'), 'Keep the HTTP readiness probe of inventory on port 9898: repair the pod, do not remove the probe'
    status = deployment.get('status', {})
    replicas = deployment['spec'].get('replicas', 1)
    assert status.get('observedGeneration', 0) >= deployment['metadata']['generation'], 'The inventory rollout has not been observed yet'
    assert status.get('readyReplicas', 0) == replicas and status.get('updatedReplicas', 0) == replicas, 'Every inventory pod must be updated and ready'
    service_port('inventory')
    service_works('inventory', 'inventory')
if wants('returns-fixed'):
    port = service_port('returns')
    assert port.get('protocol', 'TCP') == 'TCP', 'The port of the Service returns must use the protocol TCP'
    service_works('returns', 'returns')
