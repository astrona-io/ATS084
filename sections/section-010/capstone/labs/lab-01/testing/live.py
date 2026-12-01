# Shared helpers for this lab's live checks. check.py runs this file in its own
# globals, so wants(), kubectl(), get() and command() are available here.
import json


def service(name):
    return get('service', name, NS)


def probe_pods():
    items = json.loads(kubectl('-n', NS, 'get', 'pods', '-l', 'app=probe', '-o', 'json'))['items']
    pods = [item for item in items if item['status'].get('podIP') and not item['metadata'].get('deletionTimestamp')]
    assert len(pods) == 2, 'The Deployment probe must run two pods'
    return pods


def probe_ips():
    return sorted(item['status']['podIP'] for item in probe_pods())


def slices(name):
    return json.loads(kubectl('-n', NS, 'get', 'endpointslices', '-l', 'kubernetes.io/service-name=' + name, '-o', 'json'))['items']


def endpoints(name):
    found = []
    for item in slices(name):
        found += item.get('endpoints') or []
    return found


def ready_addresses(name):
    """Addresses whose ready condition is true or missing (a missing condition counts as ready)."""
    found = []
    for endpoint in endpoints(name):
        if (endpoint.get('conditions') or {}).get('ready') is not False:
            found += endpoint.get('addresses') or []
    return sorted(found)


def selects_probe(spec, name):
    assert spec.get('selector') == {'app': 'probe'}, f'The Service {name} must select the probe pods with app: probe'


def http_code(url, pod='shuttle'):
    result = command(['kubectl', '-n', NS, 'exec', pod, '--', 'curl', '-s', '-m', '5', '-o', '/dev/null', '-w', '%{http_code}', url], success=False)
    return result.stdout.strip()


def expect_200(url):
    code = http_code(url)
    assert code == '200', f'shuttle must get HTTP 200 from {url}, but got {code or "no answer"}'


def port_entry(spec, service_name, **wanted):
    for entry in spec.get('ports') or []:
        if all(entry.get(key) == value for key, value in wanted.items()):
            return entry
    raise AssertionError(f'The Service {service_name} has no port entry with ' + ', '.join(f'{key} {value}' for key, value in wanted.items()))

NS = 'starfleet-084-010-cap'
OUTPOST = 'outpost-084-010-cap'

if wants('probe-repaired'):
    spec = service('probe')['spec']
    selects_probe(spec, 'probe')
    port_entry(spec, 'probe', name='http', port=80, targetPort='http')
    assert ready_addresses('probe') == probe_ips(), 'The EndpointSlice of probe must list both probe pod addresses as ready'
    expect_200(f'http://probe.{NS}:80/healthz')
if wants('legacy-slice'):
    spec = service('legacy')['spec']
    assert not spec.get('selector'), 'The Service legacy must not have a selector'
    port_entry(spec, 'legacy', port=9898)
    legacy_ip = get('pod', 'legacy-backend', OUTPOST)['status'].get('podIP')
    assert legacy_ip, 'The pod legacy-backend has no address yet'
    manual = [item for item in slices('legacy') if (item['metadata'].get('labels') or {}).get('endpointslice.kubernetes.io/managed-by') == 'staff']
    assert manual, 'The Service legacy needs an EndpointSlice labelled endpointslice.kubernetes.io/managed-by=staff'
    assert legacy_ip in ready_addresses('legacy'), f'The EndpointSlice of legacy must list the address of legacy-backend, {legacy_ip}'
    expect_200(f'http://legacy.{NS}:9898/healthz')
if wants('probe-node'):
    spec = service('probe-node')['spec']
    assert spec.get('type') == 'NodePort', 'The Service probe-node must have the type NodePort'
    assert spec.get('externalTrafficPolicy') == 'Local', 'The Service probe-node must use externalTrafficPolicy Local'
    selects_probe(spec, 'probe-node')
    port_entry(spec, 'probe-node', port=80, targetPort='http', nodePort=30080)
if wants('service-report'):
    report = get('configmap', 'service-report', NS).get('data') or {}
    live_ip = service('probe')['spec'].get('clusterIP')
    assert report.get('probe-cluster-ip') == live_ip, f'probe-cluster-ip must be the live cluster IP {live_ip}, not {report.get("probe-cluster-ip")}'
    live_count = str(len(ready_addresses('probe')))
    assert live_count == '2', 'Repair probe first: the report must count both ready probe endpoints'
    assert report.get('probe-endpoints') == live_count, f'probe-endpoints must be {live_count}, not {report.get("probe-endpoints")}'
