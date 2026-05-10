#!/usr/bin/env bash
set -euo pipefail

INVENTORY_FILE="${1:?Usage: wait_for_ssh.sh <inventory.ini>}"
SSH_USER="${TF_VAR_ssh_user:?TF_VAR_ssh_user is required}"
KEY_FILE="${HOME}/.ssh/terraform_proxmox"

mapfile -t IPS < <(awk '/ansible_host=/ {for (i=1;i<=NF;i++) if ($i ~ /^ansible_host=/) {split($i,a,"="); print a[2]}}' "$INVENTORY_FILE")

if [ "${#IPS[@]}" -eq 0 ]; then
  echo "No IP found in inventory: $INVENTORY_FILE" >&2
  exit 1
fi

for ip in "${IPS[@]}"; do
  echo "Waiting for SSH on ${SSH_USER}@${ip}"
  for attempt in $(seq 1 60); do
    if ssh -i "$KEY_FILE" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=5 "${SSH_USER}@${ip}" "echo ready" >/dev/null 2>&1; then
      echo "SSH ready on ${ip}"
      break
    fi
    if [ "$attempt" -eq 60 ]; then
      echo "SSH not ready on ${ip} after 60 attempts" >&2
      exit 1
    fi
    sleep 10
  done
done
