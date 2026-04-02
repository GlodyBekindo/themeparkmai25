# ═══════════════════════════════════════════════════════════
# PRÉREQUIS — À exécuter UNE SEULE FOIS sur le shell Proxmox
# ═══════════════════════════════════════════════════════════
#
# 1. Télécharger et convertir l'image cloud Debian 12 :
#
#    wget -O /tmp/debian.qcow2 \
#      https://cloud.debian.org/images/cloud/bookworm/latest/debian-12-genericcloud-amd64.qcow2
#    qemu-img convert -f qcow2 -O raw /tmp/debian.qcow2 \
#      /var/lib/vz/images/debian-12-genericcloud-amd64.raw
#    rm /tmp/debian.qcow2
#
# 2. Créer le template Proxmox :
#
#    qm create 9999 --name debian-template
#    qm importdisk 9999 /var/lib/vz/images/debian-12-genericcloud-amd64.raw vmdata
#    qm set 9999 --scsi0 vmdata:vm-9999-disk-0 --boot order=scsi0
#    qm set 9999 --serial0 socket --vga serial0
#    qm set 9999 --agent enabled=1
#    qm template 9999
#
# 3. Générer la clé SSH Terraform :
#
#    ssh-keygen -t ed25519 -f ~/.ssh/terraform_proxmox -N ""
#    ssh-copy-id -i ~/.ssh/terraform_proxmox.pub root@<IP_PROXMOX>
#
# ═══════════════════════════════════════════════════════════

# ── 1. Fichiers Cloud-Init ─────────────────────────────────
resource "proxmox_virtual_environment_file" "cloud_init" {
  count        = var.vm_count
  content_type = "snippets"
  datastore_id = "local"
  node_name    = var.proxmox_node

  source_raw {
    file_name = "ci-${var.vm_name_prefix}-${format("%02d", count.index + 1)}.yaml"
    data      = <<-EOT
      #cloud-config
      hostname: ${var.vm_name_prefix}-${format("%02d", count.index + 1)}
      fqdn: ${var.vm_name_prefix}-${format("%02d", count.index + 1)}.local
      timezone: Europe/Paris
      locale: fr_FR.UTF-8

      ssh_pwauth: true

      users:
        - name: ${var.ssh_user}
          shell: /bin/bash
          sudo: ALL=(ALL) NOPASSWD:ALL
          lock_passwd: false
          passwd: ${var.vm_password_hash}
          ssh_authorized_keys:
            - ${var.ssh_public_key}

      chpasswd:
        expire: false

      packages:
        - qemu-guest-agent
        - curl
        - vim

      package_update: true

      runcmd:
        - systemctl enable --now qemu-guest-agent
    EOT
  }
}

# ── 2. Création des VMs par clone du template 9999 ─────────
resource "proxmox_virtual_environment_vm" "debian" {
  count     = var.vm_count
  name      = "${var.vm_name_prefix}-${format("%02d", count.index + 1)}"
  node_name = var.proxmox_node
  vm_id     = var.vm_id_start + count.index
  on_boot   = true
  started   = true
  bios      = "seabios"

  # Clone complet depuis le template
  clone {
    vm_id   = 9999
    full    = true
    retries = 3
  }

  cpu {
    cores = var.vm_cores
    type  = "host"
  }

  memory {
    dedicated = var.vm_memory
  }

  # Disque cloné depuis le template ZFS
  disk {
    datastore_id = "vmdata"
    interface    = "scsi0"
    size         = var.vm_disk_gb
    file_format  = "raw"
    iothread     = true
    discard      = "on"
  }

  scsi_hardware = "virtio-scsi-single"

  network_device {
    bridge = "vmbr0"
    model  = "virtio"
  }

  # Cloud-Init : IP fixe + utilisateur + clé SSH
  initialization {
    datastore_id      = "vmdata"
    user_data_file_id = proxmox_virtual_environment_file.cloud_init[count.index].id

    ip_config {
      ipv4 {
        address = "${var.vm_ip_base}.${var.vm_ip_start + count.index}/24"
        gateway = var.vm_gateway
      }
    }
    dns {
      servers = [var.vm_dns]
    }
  }

  agent {
    enabled = true
  }

  boot_order = ["scsi0"]
}

# ── 3. Outputs ─────────────────────────────────────────────
output "vm_ips" {
  description = "Adresses IP des VMs"
  value = [
    for i in range(var.vm_count) :
    "${var.vm_ip_base}.${var.vm_ip_start + i}"
  ]
}

output "ssh_commands" {
  description = "Commandes SSH pour se connecter"
  value = [
    for i in range(var.vm_count) :
    "ssh ${var.ssh_user}@${var.vm_ip_base}.${var.vm_ip_start + i}"
  ]
}
