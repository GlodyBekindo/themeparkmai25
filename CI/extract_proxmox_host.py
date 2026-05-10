#!/usr/bin/env python3
"""Extract the Proxmox hostname/IP from TF_VAR_proxmox_endpoint.
Example: https://192.168.1.10:8006/ -> 192.168.1.10
"""
import os
import sys
from urllib.parse import urlparse

endpoint = os.environ.get("TF_VAR_proxmox_endpoint", "").strip()
if not endpoint:
    print("TF_VAR_proxmox_endpoint is missing", file=sys.stderr)
    sys.exit(1)

parsed = urlparse(endpoint)
host = parsed.hostname
if not host:
    print(f"Unable to parse host from TF_VAR_proxmox_endpoint={endpoint!r}", file=sys.stderr)
    sys.exit(1)

print(host)
