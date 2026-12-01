# Live checks for ats-084-lab-040-02-01. check.py runs this file with its own
# helpers (wants, kubectl, get, command, node_exec, WORKER) in scope.
import json

NS = 'starfleet-084-040-02-01'


def probe_pod():
    pods = json.loads(kubectl('-n', NS, 'get', 'pods', '-l', 'app=probe', '-o', 'json'))['items']
    pods = [item for item in pods if not item['metadata'].get('deletionTimestamp')]
    assert len(pods) == 1, 'Exactly one probe pod must run; do not replace or copy it with the app=probe label'
    return pods[0]


def evidence(key):
    data = get('configmap', 'evidence', NS).get('data') or {}
    value = (data.get(key) or '').strip()
    assert value, f'The ConfigMap evidence has no value for the key {key}'
    return value


if wants('inspector-running'):
    pod = probe_pod()
    containers = [item for item in pod['spec'].get('ephemeralContainers') or [] if item['name'] == 'inspector']
    assert containers, 'The probe pod has no ephemeral container named inspector'
    assert containers[0].get('image') == 'busybox:1.36.1', 'The inspector container must use the image busybox:1.36.1, not ' + str(containers[0].get('image'))
    assert containers[0].get('targetContainerName') == 'probe', 'The inspector container must target the probe container (--target=probe)'
    statuses = [item for item in pod.get('status', {}).get('ephemeralContainerStatuses') or [] if item['name'] == 'inspector']
    assert statuses and 'running' in (statuses[0].get('state') or {}), 'The inspector container must be running'
if wants('evidence-pod'):
    pod_name = evidence('pod-name')
    pod = probe_pod()
    assert pod_name == pod['metadata']['name'], 'pod-name must be the name of the running probe pod'
    assert evidence('pod-ip') == pod['status'].get('podIP'), 'pod-ip must be the IP address of the probe pod'
    assert evidence('node-name') == pod['spec'].get('nodeName'), 'node-name must be the node that runs the probe pod'
if wants('evidence-port'):
    port = evidence('listening-port')
    pod = probe_pod()
    live = str(pod['spec']['containers'][0]['ports'][0]['containerPort'])
    assert port == live, f'listening-port must be the TCP port the application listens on, not {port}'
if wants('evidence-service-chain'):
    chain = evidence('service-chain')
    cluster_ip = get('service', 'probe', NS)['spec']['clusterIP']
    rules = node_exec(WORKER, 'iptables-save', '-t', 'nat').stdout.splitlines()
    expected = [line.split('-j ')[-1].strip() for line in rules
                if line.startswith('-A KUBE-SERVICES ') and f'-d {cluster_ip}/32' in line and '--dport 9898' in line and '-j KUBE-SVC-' in line]
    assert expected, 'kube-proxy has no iptables rule for the cluster IP of the Service probe on the worker node'
    assert chain == expected[0], f'service-chain must be the KUBE-SVC chain for {cluster_ip}:9898, not {chain}'
