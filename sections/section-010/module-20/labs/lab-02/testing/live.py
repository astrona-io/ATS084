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

NS = 'starfleet-084-010-02-02'
ZONE_LABEL = 'topology.kubernetes.io/zone'


def node_zone(name):
    return (get('node', name, None)['metadata'].get('labels') or {}).get(ZONE_LABEL)


def ready_endpoints(name):
    found = [item for item in endpoints(name) if (item.get('conditions') or {}).get('ready') is True]
    assert len(found) == 2, f'The EndpointSlices of {name} must list both probe pods as ready endpoints'
    return found


def hint_names(endpoint, field):
    return [item.get('name') for item in (endpoint.get('hints') or {}).get(field) or []]


def distribution(name, value):
    spec = service(name)['spec']
    assert spec.get('trafficDistribution') == value, f'The Service {name} must set trafficDistribution {value}'
    selects_probe(spec, name)
    return spec


if wants('probe-same-zone'):
    resource = service('probe')
    distribution('probe', 'PreferSameZone')
    annotations = resource['metadata'].get('annotations') or {}
    assert 'service.kubernetes.io/topology-mode' not in annotations, 'Remove the topology-mode annotation from probe; it takes precedence over trafficDistribution'
    expect_200(f'http://probe.{NS}:9898/healthz')
if wants('probe-zone-hints'):
    distribution('probe', 'PreferSameZone')
    for endpoint in ready_endpoints('probe'):
        zone = endpoint.get('zone')
        assert zone and zone == node_zone(endpoint.get('nodeName')), 'Every endpoint of probe must carry the zone of its node'
        assert hint_names(endpoint, 'forZones') == [zone], f'The endpoint {endpoint.get("addresses")} of probe must have a forZones hint for {zone}'
if wants('probe-same-node'):
    distribution('probe-nearby', 'PreferSameNode')
    for endpoint in ready_endpoints('probe-nearby'):
        assert hint_names(endpoint, 'forNodes') == [endpoint.get('nodeName')], f'The endpoint {endpoint.get("addresses")} of probe-nearby must have a forNodes hint for its own node'
if wants('probe-local'):
    spec = service('probe-local')['spec']
    assert spec.get('internalTrafficPolicy') == 'Local', 'The Service probe-local must set internalTrafficPolicy Local'
    selects_probe(spec, 'probe-local')
    shuttle_node = get('pod', 'shuttle', NS)['spec'].get('nodeName')
    assert all(item['spec'].get('nodeName') == shuttle_node for item in probe_pods()), 'shuttle and the probe pods must run on the same node'
    expect_200(f'http://probe-local.{NS}:9898/healthz')
