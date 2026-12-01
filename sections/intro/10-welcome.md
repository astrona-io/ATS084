# Welcome To The Course

Welcome, and thank you for joining. This course is about one question: when a client in a Kubernetes cluster sends a request to a name, how does that request reach a healthy pod? You will build, break and fix the parts that answer this question on real clusters on your own machine. At the end, you will know which component does each step and how to check it.

This page tells you who the course is for, what you will be able to do, and how the course works. Read it once before you start. It takes about five minutes.

## Who this course is for

This course is for people who already run workloads on Kubernetes and now want to understand and control the network path to them. You should be able to create a pod, a Deployment and a Service with `kubectl`, and read a YAML file without help. You should also know basic IP networking: addresses, ports, TCP and UDP. The course explains every Kubernetes networking term the first time it appears.

Many readers prepare for the Certified Kubernetes Network Engineer (CKNE) exam. The CKNE is a performance-based exam from the Cloud Native Computing Foundation (CNCF) and the Linux Foundation. You solve tasks on live clusters within two hours, in a remote Linux desktop with a terminal and web-based tools. This course covers the Service Networking and DNS domain of that exam, which is worth 25% of the score. If you do not plan to take the exam, the course still teaches skills you can use at work every day.

## What you will be able to do

The course follows the official Service Networking and DNS objectives. When you finish, you will be able to:

- Configure Layer 4 (L4) Services: choose the Service type, map ports, set traffic policies and session affinity, and control how cluster IP addresses are allocated for IPv4 and IPv6.
- Explain how kube-proxy turns a Service into iptables, IPVS or nftables rules on each node, and run Services without kube-proxy on a network plugin such as Cilium.
- Read the DNS records that CoreDNS serves for Services and pods, change the CoreDNS configuration, and tune the DNS settings of a pod.
- Find the cause of a broken Service in a fixed order, with `kubectl`, debug containers and node tools.
- Use probes, endpoint conditions, graceful shutdown and disruption budgets, so a Service sends traffic only to pods that can answer.
- Expose Services through the Gateway API with a Gateway and routes such as HTTPRoute.

Each of these is a section of the course, and the sections come in this order.

## Words you will see

A few words come back on almost every page. The course uses the real Kubernetes terms, because these are the words you meet in the documentation, in the logs and in the exam.

- **Cluster:** a group of machines that run Kubernetes together.
- **Node:** one machine in the cluster. The control plane node runs the cluster's management parts; a worker node runs your pods.
- **Pod:** the smallest unit Kubernetes runs. Each pod gets its own IP address.
- **Service:** an object that gives a set of pods one stable virtual IP address and DNS name.
- **EndpointSlice:** an object that lists the pod addresses behind a Service and whether each one is ready.
- **kube-proxy:** the agent on each node that turns Services into packet rules.
- **CoreDNS:** the DNS server of the cluster. It answers name lookups for Services and pods.
- **Namespace:** a named group of objects inside a cluster.
- **Manifest:** a YAML file that describes a Kubernetes object you want to create.

Each module defines the other terms it needs, such as Container Network Interface (CNI) plugin, Corefile or Gateway, when they first appear.

## The example application

Every example and lab uses the same small application, so you can focus on the network setting and not on a new app each time. The workloads have short names: `bridge`, `scout`, `shuttle`, `probe` and `drifter`. Most of them run in a namespace called `starfleet`, and a second namespace called `outpost` plays the role of another team or an outside client.

The names have no technical meaning. They are just easy to tell apart in a command or a log line. In a lab, the namespace names get a number at the end, for example `starfleet-084-010-01-01`, so that each lab has its own namespaces and labs never get in each other's way.

## How the course is laid out

The course has one section for each objective. Each section starts with a short introduction to what you will learn in it. A section then has several modules, and each module covers one topic. A section ends with a capstone lab that combines its skills and a short knowledge check, and a final knowledge check covers the whole course.

A module has four kinds of pages. The landing page lists the goals, what you should know first and the order of the parts. The parts do the real teaching, one idea per part. A graded lab comes right after the part it practises. The summary page closes the module and repeats the key ideas.

Each module also comes with a playground. A playground is a private, ungraded practice environment that runs on your machine. All playgrounds and labs use kind (Kubernetes in Docker), a tool that runs each Kubernetes node as a container. Labs run in their own separate environment, so you can try things in the playground without any risk to your lab score.

## How to read a page

Each part reads like a short chapter of a book. It opens with the problem it solves, explains how the system works, and then shows it on the playground. You run each command yourself and compare your output with the output on the page. Allow about 15 minutes per part, including the hands-on steps.

Each part ends with a "Common pitfalls" box. It lists the mistakes people make most often with that topic. Read it carefully, because many exam tasks test exactly these details.

When you reach a lab, try to solve the task on your own first. The task tells you what the result must look like, and the platform checks your cluster when you submit. Open the solution only when you are done or truly stuck. You learn the most when you find the answer yourself.

Ready? The next page shows you how to set up your machine for the course.
