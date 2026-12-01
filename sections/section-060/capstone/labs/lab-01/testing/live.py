# Live checks for this lab. check.py runs this file in its own globals, so
# wants(), kubectl(), get() and command() are available here.
import json

NS = 'starfleet-084-060-cap'
OUTPOST = 'outpost-084-060-cap'
GATEWAY = 'gateways.gateway.networking.k8s.io'
HTTPROUTE = 'httproutes.gateway.networking.k8s.io'
CONTROLLER = 'gateway.envoyproxy.io/gatewayclass-controller'


def condition_map(conditions):
    return {item['type']: item['status'] for item in conditions or []}


def parent_conditions(kind, name, namespace, gateway, gateway_namespace):
    """The conditions that the Envoy Gateway controller wrote for one parent Gateway."""
    route = get(kind, name, namespace)
    for parent in route.get('status', {}).get('parents') or []:
        reference = parent.get('parentRef', {})
        if (reference.get('name') == gateway and reference.get('namespace', namespace) == gateway_namespace
                and parent.get('controllerName') == CONTROLLER):
            return condition_map(parent.get('conditions'))
    raise AssertionError(f'{kind.split(".")[0]} {name} has no status from Envoy Gateway for the Gateway {gateway}')


def expect_attached(kind, name, namespace, gateway='edge', gateway_namespace=NS):
    conditions = parent_conditions(kind, name, namespace, gateway, gateway_namespace)
    assert conditions.get('Accepted') == 'True', f'{name} is not Accepted by the Gateway {gateway}'
    assert conditions.get('ResolvedRefs') == 'True', f'The references of {name} are not resolved (ResolvedRefs is not True)'


def proxy_service(gateway_namespace=NS):
    labels = f'gateway.envoyproxy.io/owning-gateway-name=edge,gateway.envoyproxy.io/owning-gateway-namespace={gateway_namespace}'
    items = json.loads(kubectl('-n', 'envoy-gateway-system', 'get', 'service', '-l', labels, '-o', 'json'))['items']
    assert items, 'Envoy Gateway has not created a proxy Service for the Gateway edge'
    return items[0]['metadata']['name']


def request(host, path='/', headers=(), write_out=None, client_namespace=NS, gateway_namespace=NS):
    """Send one request from the shuttle pod through the proxy Service of the Gateway edge."""
    args = ['kubectl', '-n', client_namespace, 'exec', 'shuttle', '--', 'curl', '-s', '-m', '5', '-H', 'Host: ' + host]
    for header in headers:
        args += ['-H', header]
    if write_out:
        args += ['-o', '/dev/null', '-w', write_out]
    args.append(f'http://{proxy_service(gateway_namespace)}.envoy-gateway-system{path}')
    return command(args, success=False).stdout.strip()


def gateway_ready():
    gateway = get(GATEWAY, 'edge', NS)
    conditions = condition_map(gateway.get('status', {}).get('conditions'))
    assert conditions.get('Accepted') == 'True', 'The Gateway edge is not Accepted'
    assert conditions.get('Programmed') == 'True', 'The Gateway edge is not Programmed'
    return gateway


REFERENCEGRANT = 'referencegrants.gateway.networking.k8s.io'


def catalog_route():
    return get(HTTPROUTE, 'catalog', OUTPOST)


def catalog_backends(route):
    found = set()
    for rule in route['spec'].get('rules') or []:
        for item in rule.get('backendRefs') or []:
            found.add((item.get('kind', 'Service'), item['name'], item.get('namespace', OUTPOST), item.get('port'), item.get('weight', 1)))
    return found


if wants('listener-allows-routes'):
    gateway = gateway_ready()
    listeners = gateway['spec']['listeners']
    assert len(listeners) == 1 and listeners[0]['name'] == 'http', 'The Gateway edge must keep its one listener http'
    namespaces = (listeners[0].get('allowedRoutes') or {}).get('namespaces') or {}
    assert namespaces.get('from') == 'All', 'The listener http must allow routes from all namespaces'
    conditions = parent_conditions(HTTPROUTE, 'catalog', OUTPOST, 'edge', NS)
    assert conditions.get('Accepted') == 'True', 'The Gateway edge does not accept the HTTPRoute catalog yet'

if wants('grant-created'):
    grant = get(REFERENCEGRANT, 'allow-outpost', NS)
    targets = grant['spec'].get('to') or []
    assert len(targets) == 1 and targets[0].get('group') == '' and targets[0].get('kind') == 'Service', 'The grant must allow references to Services (group "" and kind Service)'
    assert not targets[0].get('name'), 'Allow every Service of the namespace: leave the name out'

if wants('weights'):
    route = catalog_route()
    expected = {
        ('Service', 'catalog-stable', NS, 9898, 90),
        ('Service', 'catalog-canary', NS, 9898, 10),
    }
    assert catalog_backends(route) == expected, 'The route must send to catalog-stable and catalog-canary in ' + NS + ' on port 9898 with the weights 90 and 10'
    conditions = parent_conditions(HTTPROUTE, 'catalog', OUTPOST, 'edge', NS)
    assert conditions.get('ResolvedRefs') == 'True', 'The backend references of the route catalog are not resolved'

if wants('legacy-redirect'):
    route = catalog_route()
    rules = [rule for rule in route['spec'].get('rules') or [] if {'type': 'PathPrefix', 'value': '/legacy'} in [match.get('path') or {} for match in rule.get('matches') or []]]
    assert len(rules) == 1, 'The route catalog needs one rule for the path prefix /legacy'
    assert not rules[0].get('backendRefs'), 'The /legacy rule must not have a backend'
    redirects = [item['requestRedirect'] for item in rules[0].get('filters') or [] if item.get('type') == 'RequestRedirect']
    assert len(redirects) == 1 and redirects[0].get('statusCode') == 301, 'The /legacy rule needs one RequestRedirect filter with the status code 301'
    expect_attached(HTTPROUTE, 'catalog', OUTPOST)
    answer = request('catalog.lab.test', '/legacy', write_out='%{http_code} %{redirect_url}')
    code, _, location = answer.partition(' ')
    assert code == '301', f'A request for /legacy returned {code or "no answer"}, not 301'
    assert location and '/legacy' not in location, 'The redirect must point away from /legacy, but the Location is: ' + (location or 'empty')

if wants('traffic'):
    catalog_route()
    gateway_ready()
    expect_attached(HTTPROUTE, 'catalog', OUTPOST)
    body = request('catalog.lab.test')
    assert 'stable-backend' in body or 'canary-backend' in body, 'A request for catalog.lab.test through the Gateway did not reach a catalog backend'
