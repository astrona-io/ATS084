import re

NS = 'starfleet-084-020-01-01'


def proxy_mode():
    """The mode line of config.conf in the ConfigMap kube-proxy, without quotes."""
    config = get('configmap', 'kube-proxy', 'kube-system').get('data', {}).get('config.conf', '')
    match = re.search(r'^mode:\s*"?([A-Za-z]*)"?\s*$', config, re.M)
    return match.group(1) if match else ''


def proxy_pods():
    """Every kube-proxy pod, which must be running, ready and not shutting down."""
    items = json.loads(kubectl('-n', 'kube-system', 'get', 'pods', '-l', 'k8s-app=kube-proxy', '-o', 'json'))['items']
    assert len(items) == 2, 'Expected one kube-proxy pod on each of the two nodes, found ' + str(len(items))
    for item in items:
        name = item['metadata']['name']
        assert not item['metadata'].get('deletionTimestamp'), f'kube-proxy pod {name} is still shutting down'
        status = item.get('status', {})
        ready = any(condition['type'] == 'Ready' and condition['status'] == 'True' for condition in status.get('conditions', []))
        assert status.get('phase') == 'Running' and ready, f'kube-proxy pod {name} must be running and ready'
    return items


def nft_table(pod):
    """The nftables table that kube-proxy writes in nftables mode."""
    result = command(['kubectl', '-n', 'kube-system', 'exec', pod, '--', 'nft', 'list', 'table', 'ip', 'kube-proxy'], success=False)
    assert result.returncode == 0, f'kube-proxy pod {pod} has no nftables table "ip kube-proxy", so it does not run in nftables mode'
    return result.stdout


def worker_address():
    node = get('node', WORKER, None)
    addresses = [item['address'] for item in node['status'].get('addresses', []) if item['type'] == 'InternalIP']
    assert addresses, 'The worker node has no InternalIP address'
    return addresses[0]


if wants('proxy-config'):
    mode = proxy_mode()
    assert mode == 'nftables', f'The mode line of config.conf in the ConfigMap kube-proxy must be nftables, found "{mode}"'

if wants('proxy-active'):
    assert proxy_mode() == 'nftables', 'Set the mode in the ConfigMap kube-proxy to nftables first'
    cluster_ip = get('service', 'probe', NS)['spec']['clusterIP']
    for item in proxy_pods():
        table = nft_table(item['metadata']['name'])
        assert cluster_ip in table, f'The nftables table of {item["metadata"]["name"]} does not hold the cluster IP {cluster_ip} of probe yet'

if wants('probe-node'):
    service = get('service', 'probe-node', NS)
    port = service['spec']['ports'][0]
    assert str(port.get('targetPort')) == '9898', 'probe-node must forward to container port 9898'
    address = worker_address()
    code = command(['kubectl', '-n', NS, 'exec', 'shuttle', '--', 'curl', '-s', '-m', '5', '-o', '/dev/null', '-w', '%{http_code}', f'http://{address}:30090/healthz'], success=False).stdout.strip()
    assert code == '200', f'shuttle must get 200 from http://{address}:30090/healthz, got "{code}"'
    worker_pods = [item['metadata']['name'] for item in proxy_pods() if item['spec'].get('nodeName') == WORKER]
    assert worker_pods, 'No kube-proxy pod runs on the worker node'
    assert '30090' in nft_table(worker_pods[0]), 'The nftables table of kube-proxy on the worker node does not hold node port 30090'
