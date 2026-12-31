#!/usr/bin/env python3
"""Read-only LightKube inventory for an Emberdeck/OKD cluster."""

from __future__ import annotations

import argparse
import json
import sys
from datetime import datetime, timezone
from pathlib import Path

from lightkube import Client
from lightkube.resources.core_v1 import Namespace, Node


def collect_inventory() -> dict:
    """Read nodes and namespaces from the active Kubernetes context."""
    client = Client()
    nodes = sorted(item.metadata.name for item in client.list(Node))
    namespaces = sorted(item.metadata.name for item in client.list(Namespace))
    return {
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "client": "LightKube",
        "read_only": True,
        "nodes": nodes,
        "node_count": len(nodes),
        "namespaces": namespaces,
        "namespace_count": len(namespaces),
    }


def main() -> int:
    parser = argparse.ArgumentParser(
        description="List Kubernetes nodes and namespaces using LightKube (read-only)."
    )
    parser.add_argument(
        "--output",
        type=Path,
        help="Optional path to write the JSON report; defaults to stdout.",
    )
    args = parser.parse_args()

    try:
        report = collect_inventory()
    except Exception as exc:  # API/auth errors vary by cluster and LightKube version.
        print(
            f"Unable to read cluster inventory: {type(exc).__name__}: {exc}",
            file=sys.stderr,
        )
        return 2

    rendered = json.dumps(report, indent=2)
    if args.output:
        args.output.write_text(rendered + "\n", encoding="utf-8")
        print(f"Inventory written to {args.output}")
    else:
        print(rendered)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
