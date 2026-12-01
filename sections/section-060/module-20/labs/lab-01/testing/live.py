# Live checks for this lab. check.py runs this file in its own globals, so
# wants(), kubectl(), get() and command() are available here.
import json

NS = 'starfleet-084-060-02-01'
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


GRPCROUTE = 'grpcroutes.gateway.networking.k8s.io'


def web_rules():
    return get(HTTPROUTE, 'web', NS)['spec'].get('rules') or []


def backends(rule):
    return [(item['name'], item.get('port')) for item in rule.get('backendRefs') or []]


def canary_rule():
    for rule in web_rules():
        for match in rule.get('matches') or []:
            headers = {(item['name'].lower(), item['value'], item.get('type', 'Exact')) for item in match.get('headers') or []}
            if ('x-env', 'canary', 'Exact') in headers:
                return rule
    raise AssertionError('The HTTPRoute web has no rule that matches the header x-env: canary')


def redirect_rule():
    for rule in web_rules():
        paths = [match.get('path') or {} for match in rule.get('matches') or []]
        if {'type': 'PathPrefix', 'value': '/old'} in paths:
            return rule
    raise AssertionError('The HTTPRoute web has no rule for the path prefix /old')


if wants('header-match'):
    rule = canary_rule()
    assert backends(rule) == [('web-green', 9898)], 'The canary rule must send requests to the Service web-green on port 9898 only'
    # The HTTPRoute CRD defaults a rule without matches to one PathPrefix / match.
    catch_all = [{}, {'path': {'type': 'PathPrefix', 'value': '/'}}]
    defaults = [item for item in web_rules() if all(match in catch_all for match in item.get('matches') or [])]
    assert defaults and backends(defaults[-1]) == [('web-blue', 9898)], 'Keep a last rule without matches that sends requests to web-blue on port 9898'
    expect_attached(HTTPROUTE, 'web', NS)
    canary = request('web.lab.test', headers=['x-env: canary'])
    assert 'green-backend' in canary, 'A request with x-env: canary did not reach web-green'
    plain = request('web.lab.test')
    assert 'blue-backend' in plain, 'A request without the header did not reach web-blue'

if wants('redirect'):
    rule = redirect_rule()
    assert not rule.get('backendRefs'), 'The redirect rule must not have a backend'
    redirects = [item['requestRedirect'] for item in rule.get('filters') or [] if item.get('type') == 'RequestRedirect']
    assert len(redirects) == 1, 'The /old rule needs one RequestRedirect filter'
    assert redirects[0].get('statusCode') == 301, 'The redirect must use the status code 301'
    assert redirects[0].get('path') == {'type': 'ReplacePrefixMatch', 'replacePrefixMatch': '/'}, 'The redirect must replace the prefix /old with /'
    expect_attached(HTTPROUTE, 'web', NS)
    answer = request('web.lab.test', '/old/items', write_out='%{http_code} %{redirect_url}')
    code, _, location = answer.partition(' ')
    assert code == '301', f'A request for /old/items returned {code or "no answer"}, not 301'
    assert location.endswith('/items') and '/old' not in location, 'The Location header must point to /items, but it is: ' + (location or 'empty')

if wants('grpc-route'):
    route = get(GRPCROUTE, 'web-grpc', NS)
    parents = route['spec'].get('parentRefs') or []
    assert len(parents) == 1 and parents[0]['name'] == 'edge', 'The GRPCRoute web-grpc must attach to the Gateway edge only'
    rules = route['spec'].get('rules') or []
    assert len(rules) == 1, 'The GRPCRoute web-grpc must have one rule'
    methods = [match.get('method') or {} for match in rules[0].get('matches') or []]
    assert len(methods) == 1 and methods[0].get('service') == 'echo.EchoService' and methods[0].get('method') == 'Echo' and methods[0].get('type', 'Exact') == 'Exact', 'The rule must match only the method Echo of the service echo.EchoService'
    assert backends(rules[0]) == [('web-grpc', 9999)], 'The rule must send requests to the Service web-grpc on port 9999'
    expect_attached(GRPCROUTE, 'web-grpc', NS)
