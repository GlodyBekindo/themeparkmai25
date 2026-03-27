# ── Connexion Proxmox ──────────────────────────────────────
proxmox_endpoint = "https://62.210.88.147:8006/"
proxmox_user     = "terraform@pve"
proxmox_password = $env:proxmox_password
proxmox_node     = "mai25-continu-devops-theme-park"

# ── VMs ────────────────────────────────────────────────────
vm_count       = 3
vm_id_start    = 100
vm_name_prefix = "debian"
vm_cores       = 2
vm_memory      = 2048
vm_disk_gb     = 20

# ── Réseau ─────────────────────────────────────────────────
vm_ip_base  = "192.168.100"
vm_ip_start = 11
vm_gateway  = "192.168.100.1"
vm_dns      = "1.1.1.1"

# ── Cloud-Init ─────────────────────────────────────────────
ssh_user       = "cyril"
ssh_public_key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJBaEintXXY+UJQtffbzoxLKoA1yAFDwVOqFf2g31GEl cyril@e16"

# Mot de passe : "Debian2025!"
# Pour regénérer : python3 -c "import crypt; print(crypt.crypt('VotreMotDePasse', crypt.mksalt(crypt.METHOD_SHA512)))"
vm_password_hash = "$6$eyXdHZo57JVV5t5Q$FlPro0c.FO9JmYJMKHowz9z7sGh2L.Z.Sj0nf64Dsu31yvz9nfWykvZT3U2I3H6Hir8m/UwurmUpkXRsk344q0"
