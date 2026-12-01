import re

NS = 'starfleet-084-020-02-01'


def kube_proxy_pods():
    """The number of pods with the label k8s-app=kube-proxy in kube-system."""
    return len(json.loads(kubectl('-n', 'kube-system', 'get', 'pods', '-l', 'k8s-app=kube-proxy', '-o', 'json'))['items'])


def no_kube_proxy():
    assert kube_proxy_pods() == 0, 'The cluster must keep running without kube-proxy pods'
    result = command(['kubectl', '-n', 'kube-system', 'get', 'daemonset', 'kube-proxy'], success=False)
    assert result.returncode != 0, 'The cluster must keep running without a kube-proxy DaemonSet'


def agent(*args):
    """Run a cilium-dbg command in one Cilium agent."""
    return command(['kubectl', '-n', 'kube-system', 'exec', 'daemonset/cilium', '-c', 'cilium-agent', '--', 'cilium-dbg', *args]).stdout


def kube_proxy_replacement():
    match = re.search(r'^KubeProxyReplacement:\s+(\S+)', agent('status'), re.M)
    assert match, 'cilium-dbg status printed no KubeProxyReplacement line'
    return match.group(1)


def node_addresses():
    addresses = []
    for node in (NODE, WORKER):
        found = [item['address'] for item in get('node', node, None)['status'].get('addresses', []) if item['type'] == 'InternalIP']
        assert found, f'Node {node} has no InternalIP address'
        addresses.append(found[0])
    return addresses


def http_code(url):
    return command(['kubectl', '-n', NS, 'exec', 'shuttle', '--', 'curl', '-s', '-m', '5', '-o', '/dev/null', '-w', '%{http_code}', url], success=False).stdout.strip()


def report():
    data = get('configmap', 'datapath-report', NS).get('data') or {}
    return data


if wants('probe-node'):
    service = get('service', 'probe-node', NS)
    port = service['spec']['ports'][0]
    assert str(port.get('targetPort')) == '9898', 'probe-node must forward to container port 9898'
    assert port.get('protocol', 'TCP') == 'TCP', 'probe-node must use TCP'

if wants('node-port-served'):
    get('service', 'probe-node', NS)
    no_kube_proxy()
    for address in node_addresses():
        code = http_code(f'http://{address}:30081/healthz')
        assert code == '200', f'shuttle must get 200 from http://{address}:30081/healthz, got "{code}"'
    assert ':30081/TCP' in agent('service', 'list'), 'cilium-dbg service list shows no frontend on node port 30081'

if wants('datapath-report'):
    data = report()
    no_kube_proxy()
    expected = {
        'kube-proxy-pods': str(kube_proxy_pods()),
        'cilium-agents-ready': str(get('daemonset', 'cilium', 'kube-system').get('status', {}).get('numberReady', '')),
        'kube-proxy-replacement': kube_proxy_replacement(),
    }
    for key, value in expected.items():
        found = (data.get(key) or '').strip()
        assert found == value, f'datapath-report key {key} must hold the live value "{value}", found "{found}"'
