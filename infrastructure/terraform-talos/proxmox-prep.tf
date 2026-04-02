# ── proxmox-prep.tf ────────────────────────────────────────────────────────────
# Prépare le nœud Proxmox avant la création des VMs :
#   1. Active le NAT (masquerading vmbr1 → vmbr0)
#   2. Configure des baux DHCP statiques dans dnsmasq pour chaque VM Talos
#      (basés sur les MACs fixes définis dans main.tf)
# S'exécute via SSH root sur le nœud Proxmox.
# ──────────────────────────────────────────────────────────────────────────────

locals {
  proxmox_ssh_host = "192.168.0.96"

  # MACs fixes pour les VMs Talos — doivent correspondre à main.tf
  talos_macs = [
    "BC:24:11:AA:BB:01",  # controlplane
    "BC:24:11:AA:BB:02",  # worker1
    "BC:24:11:AA:BB:03",  # worker2
  ]

  # IPs statiques hors de la plage DHCP dnsmasq (.50-.100)
  talos_static_ips = [
    "192.168.100.10",  # controlplane
    "192.168.100.11",  # worker1
    "192.168.100.12",  # worker2
  ]
}

# ── 1. Préparation Proxmox (NAT + dnsmasq) ───────────────────────────────────
resource "null_resource" "proxmox_prep" {
  # Re-exécute si les MACs ou IPs changent
  triggers = {
    macs = join(",", local.talos_macs)
    ips  = join(",", local.talos_static_ips)
  }

  connection {
    type        = "ssh"
    host        = local.proxmox_ssh_host
    user        = "root"
    private_key = file("~/.ssh/id_ed25519")
  }

  provisioner "remote-exec" {
    inline = [
      # ── NAT : masquerade vmbr1 → vmbr0 (idempotent) ──
      "iptables -t nat -C POSTROUTING -s 192.168.100.0/24 -o vmbr0 -j MASQUERADE 2>/dev/null || iptables -t nat -A POSTROUTING -s 192.168.100.0/24 -o vmbr0 -j MASQUERADE",
      "iptables -C FORWARD -i vmbr1 -o vmbr0 -j ACCEPT 2>/dev/null || iptables -A FORWARD -i vmbr1 -o vmbr0 -j ACCEPT",
      "iptables -C FORWARD -i vmbr0 -o vmbr1 -m state --state RELATED,ESTABLISHED -j ACCEPT 2>/dev/null || iptables -A FORWARD -i vmbr0 -o vmbr1 -m state --state RELATED,ESTABLISHED -j ACCEPT",

      # ── Persistance NAT (iptables-persistent ou post-up) ──
      "if command -v iptables-save >/dev/null 2>&1 && [ -d /etc/iptables ]; then iptables-save > /etc/iptables/rules.v4; else grep -q 'MASQUERADE' /etc/network/interfaces || sed -i '/iface vmbr1/a\\\\tpost-up iptables -t nat -A POSTROUTING -s 192.168.100.0/24 -o vmbr0 -j MASQUERADE' /etc/network/interfaces; fi",

      # ── Baux DHCP statiques dnsmasq ──
      "grep -q '${local.talos_macs[0]}' /etc/dnsmasq.d/vmbr1.conf || echo 'dhcp-host=${local.talos_macs[0]},${local.talos_static_ips[0]}' >> /etc/dnsmasq.d/vmbr1.conf",
      "grep -q '${local.talos_macs[1]}' /etc/dnsmasq.d/vmbr1.conf || echo 'dhcp-host=${local.talos_macs[1]},${local.talos_static_ips[1]}' >> /etc/dnsmasq.d/vmbr1.conf",
      "grep -q '${local.talos_macs[2]}' /etc/dnsmasq.d/vmbr1.conf || echo 'dhcp-host=${local.talos_macs[2]},${local.talos_static_ips[2]}' >> /etc/dnsmasq.d/vmbr1.conf",
      "systemctl restart dnsmasq",
    ]
  }
}

# ── 2. Routes locales : PC → chaque VM via Proxmox (routes /32) ──────────────
# On utilise des routes hôte /32 plutôt qu'une route réseau /24 pour éviter
# les conflits avec des interfaces locales (ex: virbr1 libvirt) sur le même sous-réseau.
resource "null_resource" "local_route" {
  triggers = {
    ips = join(",", local.talos_static_ips)
  }

  provisioner "local-exec" {
    command    = <<-EOT
      %{for ip in local.talos_static_ips~}
      ip route show ${ip}/32 | grep -q '${ip}' || sudo ip route add ${ip}/32 via ${local.proxmox_ssh_host}
      %{endfor~}
    EOT
    on_failure = continue
  }
}
