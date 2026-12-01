# Live checks for this lab. check.py runs this file in its own globals, so
# wants(), kubectl(), get() and command() are available here.
NS = 'starfleet-084-030-02-02'
SEARCH_DOMAIN = NS + '.svc.cluster.local'
PROBE_FQDN = 'probe.' + SEARCH_DOMAIN


def http_code(namespace, pod, url):
    """Send one HTTP request from a client pod and return the status code as text."""
    result = command(['kubectl', '-n', namespace, 'exec', pod, '--', 'curl', '-s', '-m', '5', '-o', '/dev/null', '-w', '%{http_code}', url], success=False)
    return result.stdout.strip() or 'no answer'


def kube_dns_address():
    return get('service', 'kube-dns', 'kube-system')['spec']['clusterIP']


def running_pod(name):
    """The guard of every outcome: the student's pod exists and runs."""
    pod = get('pod', name, NS)
    assert pod.get('status', {}).get('phase') == 'Running', 'The pod ' + name + ' must be running'
    return pod


if wants('tuned-resolver'):
    pod = running_pod('tuned')
    assert pod['spec'].get('dnsPolicy') == 'None', 'tuned must use dnsPolicy None'
    address = kube_dns_address()
    config = pod['spec'].get('dnsConfig') or {}
    assert config.get('nameservers') == [address], 'The only nameserver of tuned must be the cluster IP of kube-dns, ' + address

if wants('tuned-lookup'):
    pod = running_pod('tuned')
    assert pod['spec'].get('dnsPolicy') == 'None', 'tuned must use dnsPolicy None'
    config = pod['spec'].get('dnsConfig') or {}
    assert config.get('searches') == [SEARCH_DOMAIN], 'The only search domain of tuned must be ' + SEARCH_DOMAIN
    assert {'name': 'ndots', 'value': '1'} in (config.get('options') or []), 'tuned must set the DNS option ndots to 1'
    resolv = kubectl('-n', NS, 'exec', 'tuned', '--', 'cat', '/etc/resolv.conf')
    assert 'ndots:1' in resolv and SEARCH_DOMAIN in resolv, 'The resolv.conf of tuned does not show the new settings'
    code = http_code(NS, 'tuned', 'http://probe:9898/healthz')
    assert code == '200', 'tuned must reach http://probe:9898/healthz by the short name but got: ' + code

if wants('scout-host-network'):
    pod = running_pod('scout')
    assert pod['spec'].get('hostNetwork') is True, 'scout must run on the host network (hostNetwork: true)'
    assert pod['spec'].get('dnsPolicy') == 'ClusterFirstWithHostNet', 'scout must use dnsPolicy ClusterFirstWithHostNet'
    resolv = kubectl('-n', NS, 'exec', 'scout', '--', 'cat', '/etc/resolv.conf')
    assert kube_dns_address() in resolv, 'The resolv.conf of scout must name the cluster IP of kube-dns'
    code = http_code(NS, 'scout', 'http://' + PROBE_FQDN + ':9898/healthz')
    assert code == '200', 'scout must reach http://' + PROBE_FQDN + ':9898/healthz but got: ' + code
