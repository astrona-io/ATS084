# Get Your Machine Ready

Install the Astrona command-line tool, kubectl, kind, Helm, a container engine that kind can use (Podman or Docker), curl and a shell. Some labs also use `jq` to read JSON. Keep about 4 GiB of free memory for a private two-node kind cluster. Sections on the Gateway API and on kube-proxy replacement download a controller or a network plugin when the environment starts, so the machine needs internet access.

Launch the module playground from the reading interface. A graded lab starts its own environment and does not share state with the playground. Export the kubeconfig that `astrona kubeconfig <name>` returns for that environment, and check the kubectl context before you run commands. Keep your personal cluster connection separate.

Work through the reading, try the lab, and then read its solution. Record what you observe before you remove the environment. Each lab solution shows the `astrona destroy` command that removes its environment.

The environments are disposable and need no cloud account. All labs and playgrounds are marked UNTESTED: they passed static checks only and have not been run by the authors.
