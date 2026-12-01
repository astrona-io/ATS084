# Live checks for this lab. check.py runs this file in its own globals, so
# wants(), kubectl(), get() and command() are available here.
import json

NS = 'starfleet-084-050-02-01'


def web_template():
    """The pod template of the Deployment web and its container named web."""
    deployment = get('deployment', 'web', NS)
    template = deployment['spec']['template']['spec']
    containers = [item for item in template['containers'] if item['name'] == 'web']
    assert containers, 'The Deployment web must keep its container named web'
    return deployment, template, containers[0]


def web_pods():
    """The web pods that are not shutting down."""
    items = json.loads(kubectl('-n', NS, 'get', 'pods', '-l', 'app=web', '-o', 'json'))['items']
    return [item for item in items if not item['metadata'].get('deletionTimestamp')]


def http_code(url):
    result = command(['kubectl', '-n', NS, 'exec', 'shuttle', '--', 'curl', '-s', '-m', '5', '-o', '/dev/null', '-w', '%{http_code}', url], success=False)
    return result.stdout.strip()


def expect_shutdown_settings(template, container):
    assert template.get('terminationGracePeriodSeconds') == 45, 'terminationGracePeriodSeconds must be 45'
    pre_stop = (container.get('lifecycle') or {}).get('preStop') or {}
    assert pre_stop, 'The web container has no preStop hook'
    assert (pre_stop.get('sleep') or {}).get('seconds') == 5, 'The preStop hook must use the sleep action with seconds: 5'


if wants('rollout-strategy'):
    deployment, _, _ = web_template()
    strategy = deployment['spec'].get('strategy') or {}
    rolling = strategy.get('rollingUpdate') or {}
    assert strategy.get('type') == 'RollingUpdate', 'The Deployment web must use the RollingUpdate strategy'
    assert str(rolling.get('maxUnavailable')) in ('0', '0%'), 'maxUnavailable must be 0'
    assert str(rolling.get('maxSurge')) == '1', 'maxSurge must be 1'
    assert deployment['spec'].get('minReadySeconds') == 5, 'minReadySeconds must be 5'
if wants('graceful-shutdown'):
    _, template, container = web_template()
    expect_shutdown_settings(template, container)
if wants('disruption-budget'):
    budget = get('poddisruptionbudget', 'web-pdb', NS)
    spec, status = budget['spec'], budget.get('status') or {}
    assert str(spec.get('minAvailable')) == '2' and 'maxUnavailable' not in spec, 'web-pdb must set minAvailable: 2 and no maxUnavailable'
    assert spec.get('selector') == {'matchLabels': {'app': 'web'}}, 'web-pdb must select app=web'
    assert spec.get('unhealthyPodEvictionPolicy') == 'AlwaysAllow', 'web-pdb must set unhealthyPodEvictionPolicy: AlwaysAllow'
    assert status.get('observedGeneration', 0) >= budget['metadata']['generation'], 'The disruption controller has not read web-pdb yet'
    assert status.get('expectedPods') == 3, 'web-pdb must cover the three web pods'
    assert status.get('disruptionsAllowed') == 1, 'web-pdb must allow exactly one disruption when all three pods are healthy'
if wants('rolled-out'):
    _, template, container = web_template()
    expect_shutdown_settings(template, container)
    pods = web_pods()
    assert len(pods) == 3, 'Exactly three web pods must run'
    for pod in pods:
        running = [item for item in pod['spec']['containers'] if item['name'] == 'web'][0]
        assert pod['spec'].get('terminationGracePeriodSeconds') == 45 and running.get('lifecycle') == container.get('lifecycle'), 'Pod ' + pod['metadata']['name'] + ' does not run the new shutdown settings yet'
    assert http_code('http://web:9898/readyz') == '200', 'shuttle must get HTTP 200 from http://web:9898/readyz'
