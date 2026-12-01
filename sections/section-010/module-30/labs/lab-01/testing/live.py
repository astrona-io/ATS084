# Live checks for this lab. check.py runs this file in its own globals, so
# wants(), kubectl(), get() and command() are available here.
NS = 'starfleet-084-010-03-01'


def reply_from(url):
    """Send one HTTP request from shuttle and return the reply body."""
    result = command(['kubectl', '-n', NS, 'exec', 'shuttle', '--', 'curl', '-s', '-g', '-m', '5', url], success=False)
    return result.stdout if result.returncode == 0 else ''


def check_owner(address, service):
    """The IPAddress object of the address must point back to the Service."""
    parent = get('ipaddress', address, None)['spec'].get('parentRef') or {}
    owner = (parent.get('resource'), parent.get('namespace'), parent.get('name'))
    assert owner == ('services', NS, service), 'The IPAddress ' + address + ' must belong to services/' + NS + '/' + service


def check_fixed_service(service, address):
    spec = get('service', service, NS)['spec']
    assert spec.get('clusterIP') == address, service + ' must have the cluster IP ' + address
    assert spec.get('selector') == {'app': 'probe'}, service + ' must select app=probe'
    assert any(port.get('port') == 9898 for port in spec.get('ports') or []), service + ' needs port 9898'
    check_owner(address, service)
    assert '"hostname"' in reply_from('http://' + address + ':9898/'), 'shuttle must reach http://' + address + ':9898/'


if wants('probe-dual-stack'):
    spec = get('service', 'probe', NS)['spec']
    assert spec.get('ipFamilyPolicy') == 'RequireDualStack', 'probe must use ipFamilyPolicy RequireDualStack'
    assert spec.get('ipFamilies') == ['IPv4', 'IPv6'], 'probe must list ipFamilies IPv4 then IPv6'
    addresses = spec.get('clusterIPs') or []
    assert len(addresses) == 2 and ':' in addresses[1], 'probe must have an IPv4 and an IPv6 cluster IP'
    start_ip = (get('configmap', 'probe-start', NS).get('data') or {}).get('cluster-ip')
    assert start_ip and addresses[0] == start_ip, 'probe must keep its original IPv4 cluster IP ' + str(start_ip) + '; change the Service, do not recreate it'
    check_owner(addresses[1], 'probe')
    assert '"hostname"' in reply_from('http://[' + addresses[1] + ']:9898/'), 'shuttle must reach probe on its IPv6 cluster IP ' + addresses[1]

if wants('probe-static-ip'):
    check_fixed_service('probe-fixed', '10.96.0.50')

if wants('servicecidr-extra'):
    cidr = get('servicecidr', 'starfleet-extra', None)
    assert cidr['spec'].get('cidrs') == ['10.97.0.0/24'], 'starfleet-extra must hold only 10.97.0.0/24'
    ready = [condition for condition in (cidr.get('status') or {}).get('conditions') or [] if condition.get('type') == 'Ready']
    assert ready and ready[0].get('status') == 'True', 'The Ready condition of starfleet-extra must be True'

if wants('probe-extra-ip'):
    get('servicecidr', 'starfleet-extra', None)
    check_fixed_service('probe-extra', '10.97.0.20')
