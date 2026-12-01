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

NS = 'starfleet-084-010-02-01'


def endpoint_ports(name):
    found = set()
    for item in slices(name):
        for entry in item.get('ports') or []:
            found.add((entry.get('name') or '', entry.get('port')))
    return found


if wants('http-port'):
    spec = service('probe')['spec']
    port_entry(spec, 'probe', name='http', port=80, targetPort='http')
    assert ('http', 9898) in endpoint_ports('probe'), 'The EndpointSlice of probe must resolve the port http to 9898'
    expect_200(f'http://probe.{NS}:80/healthz')
if wants('metrics-port'):
    spec = service('probe')['spec']
    port_entry(spec, 'probe', name='metrics', port=9797, targetPort='metrics')
    assert ('metrics', 9797) in endpoint_ports('probe'), 'The EndpointSlice of probe must resolve the port metrics to 9797'
    expect_200(f'http://probe.{NS}:9797/metrics')
if wants('client-affinity'):
    spec = service('probe')['spec']
    assert spec.get('sessionAffinity') == 'ClientIP', 'The Service probe must use sessionAffinity ClientIP'
    timeout = ((spec.get('sessionAffinityConfig') or {}).get('clientIP') or {}).get('timeoutSeconds')
    assert timeout == 600, f'The affinity timeout of probe must be 600 seconds, not {timeout}'
    selects_probe(spec, 'probe')
if wants('probe-node-local'):
    spec = service('probe-node')['spec']
    assert spec.get('type') == 'NodePort', 'The Service probe-node must have the type NodePort'
    assert spec.get('externalTrafficPolicy') == 'Local', 'The Service probe-node must use externalTrafficPolicy Local'
    selects_probe(spec, 'probe-node')
    port_entry(spec, 'probe-node', port=80, targetPort='http')
    assert ready_addresses('probe-node') == probe_ips(), 'The EndpointSlice of probe-node must list both probe pod addresses as ready'
