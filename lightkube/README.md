# LightKube helper for Emberdeck

This folder contains an optional, read-only Kubernetes inventory helper built with the upstream [LightKube](https://github.com/canonical/lightkube) Python client.

It is intended for post-install verification of an Emberdeck/OKD cluster:
- confirm that the API is reachable using the active kubeconfig context;
- list node names;
- list namespace names;
- emit a machine-readable JSON report.

## Requirements

- Python 3.10+
- A reachable Kubernetes or OKD API
- A kubeconfig/context with permission to list Nodes and Namespaces (read-only RBAC is sufficient)
- Network access to the cluster API

## Install in an isolated virtual environment

```bash
cd lightkube
python3 -m venv .venv
. .venv/bin/activate
python -m pip install --upgrade pip
python -m pip install -r requirements.txt
```

## Run

```bash
python cluster_inventory.py
python cluster_inventory.py --output inventory.json
```

The helper uses LightKube's standard client configuration discovery (kubeconfig or in-cluster configuration). It performs only list/read calls; it does not create, patch, delete, scale, or otherwise mutate cluster resources.

## Security

- Do not commit kubeconfig files, tokens, client certificates, or private keys.
- Use a dedicated least-privilege identity that can only list Nodes and Namespaces.
- Treat inventory output as operationally sensitive; do not publish it publicly.
- This helper is not a cluster installer, health certification, or substitute for OKD's own diagnostics.
