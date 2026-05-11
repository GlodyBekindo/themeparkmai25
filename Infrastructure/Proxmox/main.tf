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
# 4. Création d'une interface vmbr1 dans proxmox
# sur le noeud, aller dans "Système > Réseau" puis faire "Créer > Linux Bridge > Nom: vmbr1 > IPv4: 192.168.100.1/24" puis "Créer"
# Activation du forwarding ip et IP masquerade
# echo “net.ipv4.ip_forward=1” >> /etc/sysctl.conf
# sysctl -p
# sysctl net.ipv4.ip_forward
#
# iptables -t nat -A POSTROUTING -s 192.168.100.0/24 -o vmbr0 -j MASQUERADE
# iptables -A FORWARD -i vmbr1 -o vmbr0 -j ACCEPT
# iptables -A FORWARD -i vmbr0 -o vmbr1 -m state --state RELATED,ESTABLISHED -j ACCEPT
#
# 5. Installation de la persistence iptables et de dnsmasq (dhcp)
# apt update
# apt install -y iptables-persistent
# apt install -y dnsmasq
#
# nano /etc/dnsmasq.d/vmbr1.conf
#
# ---
# interface=vmbr1
# bind-interfaces
# dhcp-range=192.168.100.50,192.168.100.100,12h
# dhcp-option=3,192.168.100.1
# dhcp-option=6,1.1.1.1,8.8.8.8
# port=0
# ---
#
# systemctl restart dnsmasq.service
# systemctl enable dnsmasq.service
#
# 6. Créer l'utilisateur sur proxmox (au niveau du datacenter, pas du node)
# Aller dans "Datacenter > Permissions > Utilisateurs > Ajouter > Nom: donner un nom"
# Aller dans "Datacenter > Permissions > Ajouter > Permission de l'utilisateur > Chemin d'acces: / Uti:isateur: nom donné précédement, Role: Administrator"
# Attribuer les droits...
#
# 7. Création de l'utilisateur sur le bastion (noeud pve)
# adduser cyril
# usermod -aG sudo cyril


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
    cores = count.index == 0 ? var.master_cores : var.worker_cores
    type  = "host"
  }

  memory {
    dedicated = count.index == 0 ? var.master_memory : var.worker_memory
  }

  # Disque cloné depuis le template ZFS
  disk {
    datastore_id = "vmdata"
    interface    = "scsi0"
    size         = count.index == 0 ? var.master_disk_gb : var.worker_disk_gb
    file_format  = "raw"
    iothread     = true
    discard      = "on"
  }

  scsi_hardware = "virtio-scsi-single"

  network_device {
    bridge = "vmbr1"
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
  value       = [
    for i in range(var.vm_count) :
    "${var.vm_ip_base}.${var.vm_ip_start + i}"
  ]
}

output "ssh_commands" {
  description = "Commandes SSH pour se connecter"
  value       = [
    for i in range(var.vm_count) :
    "ssh ${var.ssh_user}@${var.vm_ip_base}.${var.vm_ip_start + i}"
  ]
}
