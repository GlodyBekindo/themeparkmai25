# ── Extraction des IPs depuis le format ipconfig0 ─────────
locals {
  talos_ips = [
    for ip_cfg in var.ip :
    regex("ip=([^/]+)/", ip_cfg)[0]
  ]
  talosconfig_dir = "${path.module}/talosconfig"
}

resource "proxmox_vm_qemu" "proxmox" {
    count      = var.instance_count
    name       = element(var.name, count.index)
    target_node = var.target_node

    depends_on = [null_resource.proxmox_prep]

    #cpu
    cpu {
        cores   = 2
        sockets = 2
        type    = "host"
    }

    #memory
    memory = "4096"

    #network — MAC fixe pour que dnsmasq attribue toujours la même IP
    network {
        id      = 0
        bridge  = "vmbr1"
        model   = "virtio"
        macaddr = element(local.talos_macs, count.index)
    }

    ipconfig0  = element(var.ip, count.index)
    nameserver = var.server_dns

    #disk
    scsihw = "virtio-scsi-pci"
    #cloudinit_cdrom_storage = var.storage

    disks {
        virtio {
            virtio0 {
                disk {
                    size = var.size
                    storage = var.storage
                    iothread = true
                }
            }
        }
        ide {
            ide2 {
                cdrom {
                    iso = "local:iso/metal-amd64.iso"
                }
            }
        }
    }

    #cloud init config
    os_type = "cloud-init"
    ciuser = var.ciuser
    cipassword = var.cipwd
    sshkeys = <<EOF
    ${var.ssh_key}
    EOF

    lifecycle {
        ignore_changes = [ipconfig0, nameserver, sshkeys]
    }
}

