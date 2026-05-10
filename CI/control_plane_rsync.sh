#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 3 ]; then
  echo "Usage: control_plane_rsync.sh <terraform-outputs.json> <local-path> <remote-path>" >&2
  exit 1
fi

OUTPUTS_FILE="$1"
LOCAL_PATH="$2"
REMOTE_PATH="$3"

KEY_PATH="${THEMEPARK_SSH_KEY_PATH:-$HOME/.ssh/terraform_proxmox}"
PROXMOX_HOST="$(python3 CI/extract_proxmox_host.py)"
CONTROL_PLANE_IP="$(python3 - "$OUTPUTS_FILE" <<'PY'
import json
import sys

with open(sys.argv[1], "r", encoding="utf-8") as f:
    data = json.load(f)

print(data["vm_ips"]["value"][0])
PY
)"

rsync -az --delete \
  -e "ssh -i ${KEY_PATH} -o ProxyJump=root@${PROXMOX_HOST} -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null" \
  "$LOCAL_PATH" \
  "${TF_VAR_ssh_user}@${CONTROL_PLANE_IP}:${REMOTE_PATH}"