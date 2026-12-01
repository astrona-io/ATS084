# Live checks for this lab. check.py runs this file in its own globals, so
# wants(), kubectl(), get() and command() are available here.
import json

NS, OUTPOST = 'starfleet-084-030-01-01', 'outpost-084-030-01-01'


def http_code(namespace, pod, url):
    """Send one HTTP request from a client pod and return the status code as text."""
    result = command(['kubectl', '-n', namespace, 'exec', pod, '--', 'curl', '-s', '-m', '5', '-o', '/dev/null', '-w', '%{http_code}', url], success=False)
    return result.stdout.strip() or 'no answer'


def ready_addresses(service):
    slices = json.loads(kubectl('-n', NS, 'get', 'endpointslices', '-l', 'kubernetes.io/service-name=' + service, '-o', 'json'))['items']
    found = []
    for item in slices:
        for endpoint in item.get('endpoints') or []:
            if (endpoint.get('conditions') or {}).get('ready'):
                found += endpoint.get('addresses') or []
    return found


def cluster_domain():
    corefile = get('configmap', 'coredns', 'kube-system')['data']['Corefile']
    for line in corefile.splitlines():
        words = line.split()
        if words and words[0] == 'kubernetes' and len(words) > 1:
            return words[1]
    raise AssertionError('Could not read the cluster domain from the Corefile')


if wants('headless-service'):
    service = get('service', 'probe-pods', NS)
    assert service['spec'].get('clusterIP') == 'None', 'probe-pods must be headless (clusterIP: None)'
    assert service['spec'].get('selector') == {'app': 'probe'}, 'probe-pods must select app=probe'
    ports = service['spec'].get('ports') or []
    assert any(port.get('name') == 'http' and port.get('port') == 9898 and port.get('protocol', 'TCP') == 'TCP' for port in ports), 'probe-pods needs a TCP port 9898 named http'
    assert len(ready_addresses('probe-pods')) >= 2, 'probe-pods must list at least two ready endpoint addresses'

if wants('beacon-record'):
    pod = get('pod', 'beacon', NS)
    assert pod['spec'].get('hostname') == 'beacon', 'Set spec.hostname to beacon'
    assert pod['spec'].get('subdomain') == 'probe-pods', 'Set spec.subdomain to probe-pods'
    assert (pod['metadata'].get('labels') or {}).get('app') == 'probe', 'beacon needs the label app=probe'
    assert get('service', 'probe-pods', NS)['spec'].get('clusterIP') == 'None', 'The record needs the headless Service probe-pods'
    address = pod['status'].get('podIP')
    assert address and address in ready_addresses('probe-pods'), 'beacon must be a ready endpoint of probe-pods'
    name = 'beacon.probe-pods.' + NS + '.svc.cluster.local'
    code = http_code(NS, 'shuttle', 'http://' + name + ':9898/healthz')
    assert code == '200', 'shuttle must reach http://' + name + ':9898/healthz but got: ' + code

if wants('alias-service'):
    service = get('service', 'probe-alias', OUTPOST)
    assert service['spec'].get('type') == 'ExternalName', 'probe-alias must be an ExternalName Service'
    target = 'probe.' + NS + '.svc.cluster.local'
    assert service['spec'].get('externalName', '').rstrip('.') == target, 'probe-alias must point to ' + target
    code = http_code(OUTPOST, 'drifter', 'http://probe-alias:9898/healthz')
    assert code == '200', 'drifter must reach http://probe-alias:9898/healthz but got: ' + code

if wants('dns-report'):
    data = get('configmap', 'dns-report', NS).get('data') or {}
    domain = cluster_domain()
    assert data.get('cluster-domain') == domain, 'cluster-domain must be ' + domain
    resolv = kubectl('-n', NS, 'exec', 'shuttle', '--', 'cat', '/etc/resolv.conf')
    search = [line.split() for line in resolv.splitlines() if line.startswith('search')]
    assert search and len(search[0]) > 1, 'Could not read the search line of shuttle'
    assert data.get('first-search') == search[0][1], 'first-search must be ' + search[0][1]
    address = get('service', 'kube-dns', 'kube-system')['spec']['clusterIP']
    assert data.get('kube-dns-ip') == address, 'kube-dns-ip must be ' + address
