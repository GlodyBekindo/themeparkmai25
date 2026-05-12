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

SSH_CONFIG="$(mktemp)"
trap 'rm -f "$SSH_CONFIG"' EXIT

cat > "$SSH_CONFIG" <<EOF
Host themepark-bastion
  HostName ${PROXMOX_HOST}
  User root
  IdentityFile ${KEY_PATH}
  IdentitiesOnly yes
  StrictHostKeyChecking no
  UserKnownHostsFile /dev/null
  ConnectTimeout 10

Host themepark-control-plane
  HostName ${CONTROL_PLANE_IP}
  User ${TF_VAR_ssh_user}
  IdentityFile ${KEY_PATH}
  IdentitiesOnly yes
  ProxyJump themepark-bastion
  StrictHostKeyChecking no
  UserKnownHostsFile /dev/null
  ConnectTimeout 10
EOF

echo "Checking rsync on remote control-plane ${CONTROL_PLANE_IP}..."

ssh -F "$SSH_CONFIG" themepark-control-plane "
  if ! command -v rsync >/dev/null 2>&1; then
    echo 'rsync missing on remote control-plane. Installing it...'
    sudo bash -lc '
      set -e
      export DEBIAN_FRONTEND=noninteractive

      for i in 1 2 3 4 5; do
        apt-get update && apt-get install -y rsync && exit 0
        echo \"apt/rsync installation failed, retrying in 10 seconds...\"
        sleep 10
      done

      apt-get update
      apt-get install -y rsync
    '
  else
    echo 'rsync already installed on remote control-plane.'
  fi
"

rsync -az --delete \
  -e "ssh -F ${SSH_CONFIG}" \
  "$LOCAL_PATH" \
  "themepark-control-plane:${REMOTE_PATH}"