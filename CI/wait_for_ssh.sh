#!/usr/bin/env bash
set -euo pipefail

INVENTORY_FILE="${1:?Usage: wait_for_ssh.sh <inventory.ini> [timeout_seconds]}"
TIMEOUT_SECONDS="${2:-900}"
KEY_PATH="${THEMEPARK_SSH_KEY_PATH:-$HOME/.ssh/terraform_proxmox}"
SSH_USER="${TF_VAR_ssh_user:?TF_VAR_ssh_user is required}"
PROXMOX_HOST="$(python3 CI/extract_proxmox_host.py)"
VM_ID_START="${TF_VAR_vm_id_start:-100}"
VM_COUNT="${TF_VAR_vm_count:-3}"

mapfile -t IPS < <(awk -F'ansible_host=' '/ansible_host=/ {print $2}' "$INVENTORY_FILE" | awk '{print $1}')

if [ "${#IPS[@]}" -eq 0 ]; then
  echo "No ansible_host entries found in $INVENTORY_FILE" >&2
  exit 1
fi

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

Host 192.168.100.*
  User ${SSH_USER}
  IdentityFile ${KEY_PATH}
  IdentitiesOnly yes
  ProxyJump themepark-bastion
  StrictHostKeyChecking no
  UserKnownHostsFile /dev/null
  ConnectTimeout 10
EOF

echo "Testing Proxmox bastion SSH first: root@${PROXMOX_HOST}"

ssh -F "$SSH_CONFIG" themepark-bastion "hostname && qm list" || {
  echo "ERROR: GitLab Runner cannot SSH into Proxmox bastion root@${PROXMOX_HOST}" >&2
  exit 1
}

echo "Proxmox bastion SSH is reachable."

print_proxmox_vm_diagnostics() {
  echo "========== PROXMOX VM DIAGNOSTICS =========="

  ssh -F "$SSH_CONFIG" themepark-bastion "
    set +e

    echo '--- Proxmox hostname ---'
    hostname

    echo '--- Proxmox VM list ---'
    qm list

    echo '--- Network vmbr1 ---'
    ip addr show vmbr1 || true
    ip route || true

    echo '--- VM details ---'
    for id in \$(seq ${VM_ID_START} \$(( ${VM_ID_START} + ${VM_COUNT} - 1 ))); do
      echo
      echo \"### VM \$id ###\"
      qm status \$id || true
      qm config \$id | egrep 'name:|cores:|memory:|scsi0:|net0:|ipconfig0:|ciuser:|sshkeys:' || true
      echo '--- guest agent network, if available ---'
      qm guest cmd \$id network-get-interfaces || true
    done
  " || true

  echo "============================================"
}

for ip in "${IPS[@]}"; do
  echo "Waiting for SSH on ${SSH_USER}@${ip} via Proxmox bastion ${PROXMOX_HOST}"
  start_ts="$(date +%s)"
  last_error_file="$(mktemp)"

  until ssh -F "$SSH_CONFIG" "$ip" "echo ready" >"$last_error_file" 2>&1; do
    now_ts="$(date +%s)"

    if [ $((now_ts - start_ts)) -gt "$TIMEOUT_SECONDS" ]; then
      echo "ERROR: Timeout waiting for SSH on ${SSH_USER}@${ip}" >&2
      echo
      echo "Last SSH error:"
      cat "$last_error_file" || true
      echo
      print_proxmox_vm_diagnostics
      exit 1
    fi

    sleep 10
  done

  rm -f "$last_error_file"
  echo "SSH ready on ${ip}"
done