# Live checks for this lab. check.py runs this file in its own globals, so
# wants(), kubectl(), get() and command() are available here.
import json

NS = 'starfleet-084-060-01-01'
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


if wants('gateway'):
    gateway = gateway_ready()
    listeners = gateway['spec']['listeners']
    assert len(listeners) == 1, 'The Gateway edge must have exactly one listener'
    namespaces = (listeners[0].get('allowedRoutes') or {}).get('namespaces') or {}
    assert namespaces.get('from', 'Same') == 'Same', 'The listener http must allow routes from the same namespace only'

if wants('route'):
    route = get(HTTPROUTE, 'web', NS)
    parents = route['spec'].get('parentRefs') or []
    assert len(parents) == 1 and parents[0]['name'] == 'edge', 'The HTTPRoute web must attach to the Gateway edge only'
    assert parents[0].get('namespace', NS) == NS, 'The parent Gateway edge is in ' + NS
    for rule in route['spec'].get('rules') or []:
        for backend in rule.get('backendRefs') or []:
            assert backend.get('kind', 'Service') == 'Service' and backend['name'] == 'web', 'Every backend must be the Service web'
            assert backend.get('port') == 9898, 'The backend port is the Service port 9898'
    assert any(rule.get('backendRefs') for rule in route['spec'].get('rules') or []), 'The route needs a backend'
    expect_attached(HTTPROUTE, 'web', NS)

if wants('traffic'):
    get(HTTPROUTE, 'web', NS)
    gateway_ready()
    code = request('web.lab.test', write_out='%{http_code}')
    assert code == '200', f'A request for web.lab.test through the Gateway returned {code or "no answer"}, not 200'
    other = request('other.lab.test', write_out='%{http_code}')
    assert other == '404', f'A request for other.lab.test must find no route (404), but returned {other or "no answer"}'
