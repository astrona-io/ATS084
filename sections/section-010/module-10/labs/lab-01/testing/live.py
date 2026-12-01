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

NS = 'starfleet-084-010-01-01'

if wants('probe-endpoints'):
    spec = service('probe')['spec']
    selects_probe(spec, 'probe')
    assert ready_addresses('probe') == probe_ips(), 'The EndpointSlice of probe must list both probe pod addresses as ready'
    expect_200(f'http://probe.{NS}:9898/healthz')
if wants('probe-node'):
    spec = service('probe-node')['spec']
    assert spec.get('type') == 'NodePort', 'The Service probe-node must have the type NodePort'
    selects_probe(spec, 'probe-node')
    port_entry(spec, 'probe-node', port=9898, targetPort=9898, nodePort=30080)
    node = get('node', probe_pods()[0]['spec']['nodeName'], None)
    address = next(item['address'] for item in node['status']['addresses'] if item['type'] == 'InternalIP')
    expect_200(f'http://{address}:30080/healthz')
if wants('probe-direct'):
    spec = service('probe-direct')['spec']
    assert spec.get('clusterIP') == 'None', 'The Service probe-direct must be headless (clusterIP: None)'
    selects_probe(spec, 'probe-direct')
    assert ready_addresses('probe-direct') == probe_ips(), 'The EndpointSlice of probe-direct must list both probe pod addresses as ready'
if wants('probe-alias'):
    spec = service('probe-alias')['spec']
    assert spec.get('type') == 'ExternalName', 'The Service probe-alias must have the type ExternalName'
    assert (spec.get('externalName') or '').rstrip('.') == f'probe.{NS}.svc.cluster.local', f'probe-alias must point to probe.{NS}.svc.cluster.local'
    expect_200(f'http://probe-alias.{NS}:9898/healthz')
