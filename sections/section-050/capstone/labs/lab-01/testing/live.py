# Live checks for this lab. check.py runs this file in its own globals, so
# wants(), kubectl(), get() and command() are available here.
import json

NS = 'starfleet-084-050-cap'
GATE = 'starfleet.io/lb-registered'


def api_template():
    """The pod template of the Deployment api and its container named api."""
    deployment = get('deployment', 'api', NS)
    template = deployment['spec']['template']['spec']
    containers = [item for item in template['containers'] if item['name'] == 'api']
    assert containers, 'The Deployment api must keep its container named api'
    return template, containers[0]


def expect_http_probe(container, field, path):
    probe = container.get(field)
    assert probe, f'The api container has no {field}'
    action = probe.get('httpGet') or {}
    assert action.get('path') == path, f'The {field} must check {path}, not {action.get("path")}'
    assert str(action.get('port')) == '9898', f'The {field} must use port 9898'
    assert probe.get('periodSeconds') == 5, f'The {field} must use periodSeconds 5'


def api_pods():
    """The api pods that are not shutting down."""
    items = json.loads(kubectl('-n', NS, 'get', 'pods', '-l', 'app=api', '-o', 'json'))['items']
    return [item for item in items if not item['metadata'].get('deletionTimestamp')]


def has_gate(spec):
    return any(item.get('conditionType') == GATE for item in spec.get('readinessGates') or [])


def gate_status(pod):
    for condition in pod['status'].get('conditions') or []:
        if condition.get('type') == GATE:
            return condition.get('status')
    return None


def http_code(url):
    result = command(['kubectl', '-n', NS, 'exec', 'shuttle', '--', 'curl', '-s', '-m', '5', '-o', '/dev/null', '-w', '%{http_code}', url], success=False)
    return result.stdout.strip()


if wants('probes-fixed'):
    _, container = api_template()
    expect_http_probe(container, 'livenessProbe', '/healthz')
    expect_http_probe(container, 'readinessProbe', '/readyz')
if wants('readiness-gate'):
    template, _ = api_template()
    assert has_gate(template), f'The api pod template must have the readiness gate {GATE}'
    pods = api_pods()
    assert pods, 'No api pods run'
    for pod in pods:
        assert has_gate(pod['spec']), 'Pod ' + pod['metadata']['name'] + ' was not created from the template with the readiness gate'
        assert gate_status(pod) == 'True', 'Pod ' + pod['metadata']['name'] + f' does not have the condition {GATE} set to True'
if wants('graceful-shutdown'):
    template, container = api_template()
    assert template.get('terminationGracePeriodSeconds') == 40, 'terminationGracePeriodSeconds must be 40'
    pre_stop = (container.get('lifecycle') or {}).get('preStop') or {}
    assert (pre_stop.get('sleep') or {}).get('seconds') == 5, 'The preStop hook must use the sleep action with seconds: 5'
if wants('disruption-budget'):
    spec = get('poddisruptionbudget', 'api-pdb', NS)['spec']
    assert str(spec.get('maxUnavailable')) == '1' and 'minAvailable' not in spec, 'api-pdb must set maxUnavailable: 1 and no minAvailable'
    assert spec.get('selector') == {'matchLabels': {'app': 'api'}}, 'api-pdb must select app=api'
    assert spec.get('unhealthyPodEvictionPolicy') == 'AlwaysAllow', 'api-pdb must set unhealthyPodEvictionPolicy: AlwaysAllow'
if wants('rolled-out'):
    template, _ = api_template()
    assert has_gate(template), 'The Deployment api has no readiness gate yet'
    pods = api_pods()
    assert len(pods) == 3, 'Exactly three api pods must run'
    for pod in pods:
        assert has_gate(pod['spec']), 'Pod ' + pod['metadata']['name'] + ' does not run the new template yet'
        ready = [item for item in pod['status'].get('conditions') or [] if item.get('type') == 'Ready']
        assert ready and ready[0].get('status') == 'True', 'Pod ' + pod['metadata']['name'] + ' is not Ready'
    slices = json.loads(kubectl('-n', NS, 'get', 'endpointslices', '-l', 'kubernetes.io/service-name=api', '-o', 'json'))['items']
    ready_addresses = {address for item in slices for endpoint in item.get('endpoints') or [] if (endpoint.get('conditions') or {}).get('ready') for address in endpoint.get('addresses') or []}
    assert ready_addresses == {pod['status'].get('podIP') for pod in pods}, 'The EndpointSlices of api must list the three api pods as ready'
    assert http_code('http://api:9898/readyz') == '200', 'shuttle must get HTTP 200 from http://api:9898/readyz'
