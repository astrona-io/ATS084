# Live checks for this lab. check.py runs this file in its own globals, so
# wants(), kubectl(), get() and command() are available here.
import json
import time

NS, OUTPOST = 'starfleet-084-030-cap', 'outpost-084-030-cap'
REWRITE_TARGET = 'probe.' + NS + '.svc.cluster.local'


def server_blocks(corefile):
    """Split a Corefile into (zones, lines) per top-level server block; each line is (depth, words)."""
    blocks, depth, header, body = [], 0, None, []
    for raw in corefile.splitlines():
        line = raw.split('#', 1)[0].strip()
        if not line:
            continue
        if depth == 0 and line.endswith('{'):
            header, body, depth = line[:-1].split(), [], 1
            continue
        words = line.replace('{', ' ').replace('}', ' ').split()
        if words:
            body.append((depth, words))
        depth += line.count('{') - line.count('}')
        if depth == 0:
            blocks.append((header, body))
    return blocks


def zone_names(header):
    return {zone.split(':')[0].rstrip('.') or '.' for zone in header}


def block_for(zone):
    corefile = get('configmap', 'coredns', 'kube-system')['data']['Corefile']
    for header, body in server_blocks(corefile):
        if zone in zone_names(header):
            return body
    return None


def plugins(body):
    """The plugin lines of a server block (depth 1), as lists of words."""
    return [words for depth, words in body if depth == 1]


def first_words(body):
    return [words[0] for words in plugins(body)]


def plugin_lines(body, name):
    """The lines inside the { } of one plugin, for example hosts."""
    inside, found = [], False
    for depth, words in body:
        if depth == 1:
            found = words[0] == name
        elif found:
            inside.append(words)
    return inside


def root_block_intact():
    """The guard folded into every CoreDNS outcome: the default plugins stay and CoreDNS is ready."""
    body = block_for('.')
    assert body is not None, 'The Corefile needs its root server block .:53'
    words = first_words(body)
    for plugin in ('errors', 'health', 'ready', 'kubernetes', 'forward', 'cache', 'reload'):
        assert plugin in words, 'Keep the ' + plugin + ' plugin in the root server block'
    deployment = get('deployment', 'coredns', 'kube-system')
    replicas = deployment['spec'].get('replicas', 1)
    assert deployment['status'].get('readyReplicas', 0) == replicas >= 1, 'Every CoreDNS replica must be ready'
    return body


def retry(check, expected, attempts=3, pause=5):
    """CoreDNS needs time to load a new Corefile, so try a live check a few times."""
    for attempt in range(attempts):
        result = check()
        if expected(result) or attempt == attempts - 1:
            return result
        time.sleep(pause)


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
    for words in plugins(block_for('.') or []):
        if words[0] == 'kubernetes' and len(words) > 1:
            return words[1]
    raise AssertionError('Could not read the cluster domain from the Corefile')


if wants('headless-repaired'):
    service = get('service', 'probe-pods', NS)
    assert service['spec'].get('clusterIP') == 'None', 'probe-pods must be headless (clusterIP: None)'
    assert service['spec'].get('selector') == {'app': 'probe'}, 'probe-pods must select app=probe'
    ports = service['spec'].get('ports') or []
    assert any(port.get('name') == 'http' and port.get('port') == 9898 and port.get('protocol', 'TCP') == 'TCP' for port in ports), 'probe-pods needs a TCP port 9898 named http'
    assert len(ready_addresses('probe-pods')) >= 2, 'probe-pods must list at least two ready endpoint addresses'

if wants('alias-repaired'):
    service = get('service', 'probe-alias', OUTPOST)
    assert service['spec'].get('type') == 'ExternalName', 'probe-alias must stay an ExternalName Service'
    assert service['spec'].get('externalName', '').rstrip('.') == REWRITE_TARGET, 'probe-alias must point to ' + REWRITE_TARGET
    code = http_code(OUTPOST, 'drifter', 'http://probe-alias:9898/healthz')
    assert code == '200', 'drifter must reach http://probe-alias:9898/healthz but got: ' + code

if wants('rewrite-name'):
    body = root_block_intact()
    rules = [words for words in plugins(body) if words[0] == 'rewrite']
    assert any('status.lab.test' in [word.rstrip('.') for word in rule] and REWRITE_TARGET in [word.rstrip('.') for word in rule] for rule in rules), 'The root server block needs a rewrite rule from status.lab.test to ' + REWRITE_TARGET
    code = retry(lambda: http_code(NS, 'shuttle', 'http://status.lab.test:9898/healthz'), lambda result: result == '200')
    assert code == '200', 'shuttle must reach http://status.lab.test:9898/healthz but got: ' + code

if wants('tuned-pod'):
    pod = get('pod', 'tuned', NS)
    assert pod['spec'].get('dnsPolicy') == 'None', 'tuned must use dnsPolicy None'
    address = get('service', 'kube-dns', 'kube-system')['spec']['clusterIP']
    config = pod['spec'].get('dnsConfig') or {}
    assert config.get('nameservers') == [address], 'The only nameserver of tuned must be the cluster IP of kube-dns, ' + address
    assert config.get('searches') == [NS + '.svc.cluster.local'], 'The only search domain of tuned must be ' + NS + '.svc.cluster.local'
    assert {'name': 'ndots', 'value': '1'} in (config.get('options') or []), 'tuned must set the DNS option ndots to 1'
    resolv = kubectl('-n', NS, 'exec', 'tuned', '--', 'cat', '/etc/resolv.conf')
    assert 'ndots:1' in resolv and address in resolv, 'The resolv.conf of tuned does not show the new settings'
    code = http_code(NS, 'tuned', 'http://probe:9898/healthz')
    assert code == '200', 'tuned must reach http://probe:9898/healthz by the short name but got: ' + code

if wants('report-values'):
    data = get('configmap', 'dns-report', NS).get('data') or {}
    domain = cluster_domain()
    assert data.get('cluster-domain') == domain, 'cluster-domain must be ' + domain
    address = get('service', 'kube-dns', 'kube-system')['spec']['clusterIP']
    assert data.get('kube-dns-ip') == address, 'kube-dns-ip must be ' + address
    count = str(len(ready_addresses('probe-pods')))
    assert get('service', 'probe-pods', NS)['spec'].get('clusterIP') == 'None', 'Count the endpoints after probe-pods is headless'
    assert data.get('headless-addresses') == count, 'headless-addresses must be ' + count
