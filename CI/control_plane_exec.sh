#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -lt 2 ]; then
  echo "Usage: control_plane_exec.sh <terraform-outputs.json> <remote-command>" >&2
  exit 1
fi

OUTPUTS_FILE="$1"
shift
REMOTE_COMMAND="$*"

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

ssh -i "$KEY_PATH" \
  -o ProxyJump="root@${PROXMOX_HOST}" \
  -o StrictHostKeyChecking=no \
  -o UserKnownHostsFile=/dev/null \
  "${TF_VAR_ssh_user}@${CONTROL_PLANE_IP}" \
  "$REMOTE_COMMAND"