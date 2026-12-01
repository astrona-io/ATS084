# Live checks for this lab. check.py runs this file in its own globals, so
# wants(), kubectl(), get() and command() are available here.
import json

NS = 'starfleet-084-050-01-01'


def web_container():
    """The container named web in the template of the Deployment web."""
    deployment = get('deployment', 'web', NS)
    containers = [item for item in deployment['spec']['template']['spec']['containers'] if item['name'] == 'web']
    assert containers, 'The Deployment web must keep its container named web'
    return containers[0]


def expect_http_probe(field, path, period, threshold):
    container = web_container()
    probe = container.get(field)
    assert probe, f'The web container has no {field}'
    action = probe.get('httpGet')
    assert action, f'The {field} must use httpGet'
    assert action.get('path') == path, f'The {field} must check {path}, not {action.get("path")}'
    assert str(action.get('port')) == '9898', f'The {field} must use port 9898'
    assert probe.get('periodSeconds') == period, f'The {field} must use periodSeconds {period}'
    assert probe.get('failureThreshold') == threshold, f'The {field} must use failureThreshold {threshold}'


def web_pods():
    """The web pods that are not shutting down."""
    items = json.loads(kubectl('-n', NS, 'get', 'pods', '-l', 'app=web', '-o', 'json'))['items']
    return [item for item in items if not item['metadata'].get('deletionTimestamp')]


def slice_endpoints(service):
    items = json.loads(kubectl('-n', NS, 'get', 'endpointslices', '-l', 'kubernetes.io/service-name=' + service, '-o', 'json'))['items']
    return [endpoint for item in items for endpoint in item.get('endpoints') or []]


def http_code(url):
    result = command(['kubectl', '-n', NS, 'exec', 'shuttle', '--', 'curl', '-s', '-m', '5', '-o', '/dev/null', '-w', '%{http_code}', url], success=False)
    return result.stdout.strip()


if wants('startup-probe'):
    expect_http_probe('startupProbe', '/healthz', 2, 30)
if wants('liveness-probe'):
    expect_http_probe('livenessProbe', '/healthz', 10, 3)
if wants('readiness-probe'):
    expect_http_probe('readinessProbe', '/readyz', 5, 2)
if wants('peer-service'):
    spec = get('service', 'web-peers', NS)['spec']
    assert spec.get('clusterIP') == 'None', 'The Service web-peers must be headless (clusterIP: None)'
    assert spec.get('publishNotReadyAddresses') is True, 'The Service web-peers must set publishNotReadyAddresses: true'
    assert spec.get('selector') == {'app': 'web'}, 'The Service web-peers must select only app=web'
    assert any(item.get('port') == 9898 and str(item.get('targetPort')) == '9898' for item in spec.get('ports') or []), 'The Service web-peers must expose port 9898 to target port 9898'
    published = {address for endpoint in slice_endpoints('web-peers') for address in endpoint.get('addresses') or []}
    pod_ips = {pod['status'].get('podIP') for pod in web_pods() if pod['status'].get('podIP')}
    assert pod_ips and pod_ips <= published, 'The EndpointSlices of web-peers must list every web pod, ready or not'
if wants('rolled-out'):
    template = web_container()
    for field in ('startupProbe', 'livenessProbe', 'readinessProbe'):
        assert template.get(field), f'The Deployment web has no {field} yet'
    pods = web_pods()
    assert len(pods) == 2, 'Exactly two web pods must run'
    for pod in pods:
        container = [item for item in pod['spec']['containers'] if item['name'] == 'web'][0]
        assert all(container.get(field) == template.get(field) for field in ('startupProbe', 'livenessProbe', 'readinessProbe')), 'Pod ' + pod['metadata']['name'] + ' does not run the new probes yet'
    ready = {address for endpoint in slice_endpoints('web') if (endpoint.get('conditions') or {}).get('ready') for address in endpoint.get('addresses') or []}
    assert ready == {pod['status'].get('podIP') for pod in pods}, 'The EndpointSlices of web must list both web pods as ready'
    assert http_code('http://web:9898/readyz') == '200', 'shuttle must get HTTP 200 from http://web:9898/readyz'
