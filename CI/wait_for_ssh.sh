#!/usr/bin/env bash
set -euo pipefail

INVENTORY_FILE="${1:?Usage: wait_for_ssh.sh <inventory.ini> [timeout_seconds]}"
TIMEOUT_SECONDS="${2:-900}"
KEY_PATH="${THEMEPARK_SSH_KEY_PATH:-$HOME/.ssh/terraform_proxmox}"
SSH_USER="${TF_VAR_ssh_user:?TF_VAR_ssh_user is required}"
PROXMOX_HOST="$(python3 CI/extract_proxmox_host.py)"

mapfile -t IPS < <(awk -F'ansible_host=' '/ansible_host=/ {print $2}' "$INVENTORY_FILE" | awk '{print $1}')

if [ "${#IPS[@]}" -eq 0 ]; then
  echo "No ansible_host entries found in $INVENTORY_FILE" >&2
  exit 1
fi

for ip in "${IPS[@]}"; do
  echo "Waiting for SSH on ${SSH_USER}@${ip} via Proxmox bastion ${PROXMOX_HOST}"
  start_ts="$(date +%s)"

  until ssh -i "$KEY_PATH" \
    -o ProxyJump="root@${PROXMOX_HOST}" \
    -o StrictHostKeyChecking=no \
    -o UserKnownHostsFile=/dev/null \
    -o ConnectTimeout=10 \
    "${SSH_USER}@${ip}" "echo ready" >/dev/null 2>&1; do

    now_ts="$(date +%s)"
    if [ $((now_ts - start_ts)) -gt "$TIMEOUT_SECONDS" ]; then
      echo "Timeout waiting for SSH on ${ip}" >&2
      exit 1
    fi

    sleep 10
  done

  echo "SSH ready on ${ip}"
done