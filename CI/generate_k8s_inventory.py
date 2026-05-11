#!/usr/bin/env python3
"""Generate Ansible inventory from Terraform JSON outputs.

The inventory uses the Proxmox node as SSH bastion because Kubernetes VM IPs
are private on vmbr1.
"""

import json
import os
import sys
from pathlib import Path
from urllib.parse import urlparse

if len(sys.argv) != 3:
    print(
        "Usage: generate_k8s_inventory.py <terraform-outputs.json> <inventory-output.ini>",
        file=sys.stderr,
    )
    sys.exit(1)

outputs_path = Path(sys.argv[1])
inventory_path = Path(sys.argv[2])

if not outputs_path.exists():
    print(f"Terraform output file not found: {outputs_path}", file=sys.stderr)
    sys.exit(1)

with outputs_path.open("r", encoding="utf-8") as f:
    outputs = json.load(f)

try:
    vm_ips = outputs["vm_ips"]["value"]
except KeyError as exc:
    print("Terraform output must contain vm_ips", file=sys.stderr)
    raise SystemExit(1) from exc

if len(vm_ips) < 3:
    print(f"Need at least 3 VM IPs, got: {vm_ips}", file=sys.stderr)
    sys.exit(1)

endpoint = os.environ.get("TF_VAR_proxmox_endpoint", "").strip()
proxmox_host = urlparse(endpoint).hostname

if not proxmox_host:
    print("Unable to extract Proxmox host from TF_VAR_proxmox_endpoint", file=sys.stderr)
    sys.exit(1)

ssh_user = os.environ.get("TF_VAR_ssh_user")

if not ssh_user:
    print("TF_VAR_ssh_user is missing", file=sys.stderr)
    sys.exit(1)

private_key = os.environ.get(
    "THEMEPARK_SSH_KEY_PATH",
    os.path.expanduser("~/.ssh/terraform_proxmox"),
)

vm_name_prefix = os.environ.get("TF_VAR_vm_name_prefix", "debian")
vm_ip_base = os.environ.get("TF_VAR_vm_ip_base", ".".join(vm_ips[0].split(".")[:3]))

k8s_version_minor = os.environ.get("THEMEPARK_K8S_VERSION_MINOR", "1.34")
pod_network_cidr = os.environ.get("THEMEPARK_POD_NETWORK_CIDR", "192.168.0.0/16")
metallb_range = os.environ.get(
    "THEMEPARK_METALLB_RANGE",
    f"{vm_ip_base}.240-{vm_ip_base}.250",
)

control_plane = vm_ips[0]
workers = vm_ips[1:]

inventory_path.parent.mkdir(parents=True, exist_ok=True)

proxy_command = (
    f"ssh -i {private_key} "
    "-o IdentitiesOnly=yes "
    "-o StrictHostKeyChecking=no "
    "-o UserKnownHostsFile=/dev/null "
    "-o ConnectTimeout=10 "
    f"-W %h:%p root@{proxmox_host}"
)

common_args = (
    f'-o ProxyCommand="{proxy_command}" '
    "-o IdentitiesOnly=yes "
    "-o StrictHostKeyChecking=no "
    "-o UserKnownHostsFile=/dev/null "
    "-o ConnectTimeout=10"
)

lines = []

lines.append("[kube_control_plane]")
lines.append(f"{vm_name_prefix}-01 ansible_host={control_plane}")
lines.append("")

lines.append("[kube_workers]")
for index, ip in enumerate(workers, start=2):
    lines.append(f"{vm_name_prefix}-{index:02d} ansible_host={ip}")
lines.append("")

lines.append("[k8s:children]")
lines.append("kube_control_plane")
lines.append("kube_workers")
lines.append("")

lines.append("[k8s:vars]")
lines.append(f"ansible_user={ssh_user}")
lines.append(f"ansible_ssh_private_key_file={private_key}")
lines.append(f"ansible_ssh_common_args='{common_args}'")
lines.append(f"control_plane_ip={control_plane}")
lines.append(f"k8s_version_minor={k8s_version_minor}")
lines.append(f"pod_network_cidr={pod_network_cidr}")
lines.append(f"metallb_ip_range={metallb_range}")
lines.append("")

inventory_path.write_text("\n".join(lines), encoding="utf-8")
print(inventory_path.read_text(encoding="utf-8"))