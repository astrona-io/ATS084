NS = 'starfleet-084-020-cap'


def ready_endpoints(service):
    """The ready endpoint addresses of a Service, read from its EndpointSlices."""
    slices = json.loads(kubectl('-n', NS, 'get', 'endpointslices', '-l', 'kubernetes.io/service-name=' + service, '-o', 'json'))['items']
    addresses = []
    for item in slices:
        for endpoint in item.get('endpoints') or []:
            if (endpoint.get('conditions') or {}).get('ready'):
                addresses.append(endpoint['addresses'][0])
    return addresses


def kube_proxy_pods():
    return len(json.loads(kubectl('-n', 'kube-system', 'get', 'pods', '-l', 'k8s-app=kube-proxy', '-o', 'json'))['items'])


def http_code(url):
    return command(['kubectl', '-n', NS, 'exec', 'shuttle', '--', 'curl', '-s', '-m', '5', '-o', '/dev/null', '-w', '%{http_code}', url], success=False).stdout.strip()


def worker_address():
    found = [item['address'] for item in get('node', WORKER, None)['status'].get('addresses', []) if item['type'] == 'InternalIP']
    assert found, 'The worker node has no InternalIP address'
    return found[0]


def report():
    return get('configmap', 'datapath-report', NS).get('data') or {}


def expect_report(data, key, value):
    found = (data.get(key) or '').strip()
    assert found == value, f'datapath-report key {key} must hold the live value "{value}", found "{found}"'


if wants('probe-repaired'):
    service = get('service', 'probe', NS)
    assert service['spec'].get('selector') == {'app': 'probe'}, 'The Service probe must select app=probe'
    ports = service['spec'].get('ports') or []
    assert len(ports) == 1 and ports[0].get('port') == 80 and str(ports[0].get('targetPort')) == 'http', 'The Service probe must expose port 80 and forward to the container port named http'
    count = len(ready_endpoints('probe'))
    assert count == 2, f'The Service probe must have 2 ready endpoints, found {count}'
    code = http_code(f'http://probe.{NS}:80/healthz')
    assert code == '200', f'shuttle must get 200 from http://probe.{NS}:80/healthz, got "{code}"'

if wants('probe-node-local'):
    get('service', 'probe-node', NS)
    address = worker_address()
    code = http_code(f'http://{address}:30082/healthz')
    assert code == '200', f'shuttle must get 200 from http://{address}:30082/healthz, got "{code}"'
    services = command(['kubectl', '-n', 'kube-system', 'exec', 'daemonset/cilium', '-c', 'cilium-agent', '--', 'cilium-dbg', 'service', 'list']).stdout
    assert ':30082/TCP' in services, 'cilium-dbg service list shows no frontend on node port 30082'

if wants('report-datapath'):
    data = report()
    assert kube_proxy_pods() == 0, 'The cluster must keep running without kube-proxy pods'
    expect_report(data, 'kube-proxy-pods', '0')
    expect_report(data, 'cilium-agents-ready', str(get('daemonset', 'cilium', 'kube-system').get('status', {}).get('numberReady', '')))

if wants('report-probe'):
    data = report()
    expect_report(data, 'probe-cluster-ip', get('service', 'probe', NS)['spec']['clusterIP'])
    expect_report(data, 'probe-endpoints', str(len(ready_endpoints('probe'))))
    assert data.get('probe-endpoints', '').strip() == '2', 'Write the report after the repair: probe must count 2 ready endpoints'
