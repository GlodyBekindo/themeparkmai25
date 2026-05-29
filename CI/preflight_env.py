#!/usr/bin/env python3
"""CI preflight checks for the Theme Park Proxmox/Kubernetes pipeline.

Hard failures are limited to values that make the pipeline impossible.
Sizing recommendations are warnings by default because the active GitLab
variables are the source of truth for this infrastructure.

Set THEMEPARK_STRICT_PREFLIGHT=true to make sizing recommendations blocking.
"""
import os
import sys

required = [
    "PROXMOX_SSH_PRIVATE_KEY",
    "SSH_KNOWN_HOSTS",
    "TF_VAR_proxmox_endpoint",
    "TF_VAR_proxmox_node",
    "TF_VAR_proxmox_password",
    "TF_VAR_proxmox_user",
    "TF_VAR_ssh_public_key",
    "TF_VAR_ssh_user",
    "TF_VAR_vm_cores",
    "TF_VAR_vm_count",
    "TF_VAR_vm_disk_gb",
    "TF_VAR_vm_dns",
    "TF_VAR_vm_gateway",
    "TF_VAR_vm_id_start",
    "TF_VAR_vm_ip_base",
    "TF_VAR_vm_ip_start",
    "TF_VAR_vm_memory",
    "TF_VAR_vm_name_prefix",
    "TF_VAR_vm_password_hash",
    "MINIO_ROOT_USER",
    "MINIO_ROOT_PASSWORD",
]

missing = [name for name in required if not os.environ.get(name)]
if missing:
    print("Preflight failed: missing required GitLab CI/CD variables:", file=sys.stderr)
    for name in missing:
        print(f"- {name}", file=sys.stderr)
    sys.exit(1)

errors: list[str] = []
warnings: list[str] = []


def as_int(name: str) -> int:
    value = os.environ.get(name, "")
    try:
        return int(value)
    except ValueError:
        errors.append(f"{name} must be an integer, got {value!r}")
        return 0


vm_count = as_int("TF_VAR_vm_count")
vm_memory = as_int("TF_VAR_vm_memory")
vm_cores = as_int("TF_VAR_vm_cores")
vm_disk_gb = as_int("TF_VAR_vm_disk_gb")

if vm_count < 3:
    errors.append("TF_VAR_vm_count must be >= 3 for 1 control-plane + at least 2 worker nodes")

if vm_cores < 2:
    warnings.append("TF_VAR_vm_cores is below the recommended value: expected >= 2 per VM")

if vm_memory < 4096:
    warnings.append(
        "TF_VAR_vm_memory is below the recommended value: expected >= 4096 MiB per VM for Kubernetes + Online Boutique"
    )

if vm_disk_gb < 30:
    warnings.append("TF_VAR_vm_disk_gb is below the recommended value: expected >= 30 GiB per VM")

strict = os.environ.get("THEMEPARK_STRICT_PREFLIGHT", "").lower() in {
    "1",
    "true",
    "yes",
    "y",
}

if strict and warnings:
    errors.extend(warnings)
    warnings = []

if warnings:
    print("Preflight warnings:", file=sys.stderr)
    for warning in warnings:
        print(f"- {warning}", file=sys.stderr)
    print("Pipeline continues because THEMEPARK_STRICT_PREFLIGHT is not enabled.", file=sys.stderr)

if errors:
    print("Preflight failed:", file=sys.stderr)
    for error in errors:
        print(f"- {error}", file=sys.stderr)
    sys.exit(1)

print("Preflight OK: required variables are present and blocking checks passed.")