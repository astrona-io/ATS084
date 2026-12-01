# Live checks for this lab. check.py runs this file in its own globals, so
# wants(), kubectl(), get() and command() are available here.
import time

NS = 'starfleet-084-030-02-01'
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


def http_code(pod, url):
    result = command(['kubectl', '-n', NS, 'exec', pod, '--', 'curl', '-s', '-m', '5', '-o', '/dev/null', '-w', '%{http_code}', url], success=False)
    return result.stdout.strip() or 'no answer'


def lookup(name):
    result = command(['kubectl', '-n', NS, 'exec', 'lookup', '--', 'nslookup', name], success=False)
    return result.stdout


if wants('rewrite-name'):
    body = root_block_intact()
    rules = [words for words in plugins(body) if words[0] == 'rewrite']
    assert any('status.lab.test' in [word.rstrip('.') for word in rule] and REWRITE_TARGET in [word.rstrip('.') for word in rule] for rule in rules), 'The root server block needs a rewrite rule from status.lab.test to ' + REWRITE_TARGET
    code = retry(lambda: http_code('shuttle', 'http://status.lab.test:9898/healthz'), lambda result: result == '200')
    assert code == '200', 'shuttle must reach http://status.lab.test:9898/healthz but got: ' + code

if wants('stub-zone'):
    stub = block_for('corp.test')
    assert stub is not None, 'Add a separate server block for corp.test'
    assert ['forward', '.', '192.0.2.53'] in [words[:3] for words in plugins(stub)], 'The corp.test server block must forward . to 192.0.2.53'
    root_block_intact()

if wants('hosts-entry'):
    body = root_block_intact()
    assert 'hosts' in first_words(body), 'Add the hosts plugin to the root server block'
    entries = plugin_lines(body, 'hosts')
    assert any(words[0] == '192.0.2.10' and 'legacy.lab.test' in words[1:] for words in entries), 'The hosts plugin must map legacy.lab.test to 192.0.2.10'
    assert any(words[0] == 'fallthrough' for words in entries), 'The hosts plugin needs fallthrough so that other names still resolve'
    answer = retry(lambda: lookup('legacy.lab.test.'), lambda result: '192.0.2.10' in result)
    assert '192.0.2.10' in answer, 'lookup must resolve legacy.lab.test to 192.0.2.10'
    address = get('service', 'probe', NS)['spec']['clusterIP']
    assert address in lookup(REWRITE_TARGET + '.'), 'lookup must still resolve ' + REWRITE_TARGET + ' to ' + address

if wants('tuned-pod'):
    pod = get('pod', 'tuned', NS)
    images = [container['image'] for container in pod['spec']['containers']]
    assert images == ['curlimages/curl:8.22.0'], 'tuned must run one container with curlimages/curl:8.22.0'
    resolv = kubectl('-n', NS, 'exec', 'tuned', '--', 'cat', '/etc/resolv.conf')
    options = [line.split() for line in resolv.splitlines() if line.startswith('options')]
    assert any('ndots:2' in line for line in options), 'The resolv.conf of tuned must set ndots:2'
    code = http_code('tuned', 'http://probe:9898/healthz')
    assert code == '200', 'tuned must still reach http://probe:9898/healthz but got: ' + code
