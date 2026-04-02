# ── talos.tf ──────────────────────────────────────────────────────────────────
# Génère les secrets Talos, applique les configs sur chaque nœud,
# bootstrappe le cluster et exporte le kubeconfig.
# Dépend des VMs Proxmox créées dans main.tf.
# ──────────────────────────────────────────────────────────────────────────────

locals {
  # IPs définies dans proxmox-prep.tf — source unique de vérité
  cp_ip      = local.talos_static_ips[0]
  worker_ips = slice(local.talos_static_ips, 1, length(local.talos_static_ips))
}

# ── 1. Secrets du cluster (CA, tokens, clés) ──────────────────────────────────
resource "talos_machine_secrets" "this" {}

# ── 2. Config controlplane ────────────────────────────────────────────────────
data "talos_machine_configuration" "controlplane" {
  cluster_name     = "talos-pve"
  cluster_endpoint = "https://${local.cp_ip}:6443"
  machine_type     = "controlplane"
  machine_secrets  = talos_machine_secrets.this.machine_secrets

  config_patches = [
    yamlencode({
      machine = {
        install = {
          disk  = "/dev/vda"
          image = "ghcr.io/siderolabs/installer:v1.12.2"
        }
      }
    })
  ]
}

# ── 3. Config workers ─────────────────────────────────────────────────────────
data "talos_machine_configuration" "worker" {
  cluster_name     = "talos-pve"
  cluster_endpoint = "https://${local.cp_ip}:6443"
  machine_type     = "worker"
  machine_secrets  = talos_machine_secrets.this.machine_secrets

  config_patches = [
    yamlencode({
      machine = {
        install = {
          disk  = "/dev/vda"
          image = "ghcr.io/siderolabs/installer:v1.12.2"
        }
      }
    })
  ]
}

# ── 4. Application de la config sur le controlplane ───────────────────────────
resource "talos_machine_configuration_apply" "controlplane" {
  depends_on = [proxmox_vm_qemu.proxmox, null_resource.local_route]

  client_configuration        = talos_machine_secrets.this.client_configuration
  machine_configuration_input = data.talos_machine_configuration.controlplane.machine_configuration
  node                        = local.cp_ip
}

# ── 5. Application de la config sur les workers ───────────────────────────────
resource "talos_machine_configuration_apply" "worker" {
  count      = length(local.worker_ips)
  depends_on = [proxmox_vm_qemu.proxmox, null_resource.local_route]

  client_configuration        = talos_machine_secrets.this.client_configuration
  machine_configuration_input = data.talos_machine_configuration.worker.machine_configuration
  node                        = local.worker_ips[count.index]
}

# ── 6. Bootstrap du cluster (une seule fois sur le controlplane) ───────────────
resource "talos_machine_bootstrap" "this" {
  depends_on = [talos_machine_configuration_apply.controlplane]

  client_configuration = talos_machine_secrets.this.client_configuration
  node                 = local.cp_ip
}

# ── 7. Récupération du kubeconfig ─────────────────────────────────────────────
resource "talos_cluster_kubeconfig" "this" {
  depends_on = [talos_machine_bootstrap.this]

  client_configuration = talos_machine_secrets.this.client_configuration
  node                 = local.cp_ip
}

# ── 8. Génération du talosconfig ──────────────────────────────────────────────
data "talos_client_configuration" "this" {
  cluster_name         = "talos-pve"
  client_configuration = talos_machine_secrets.this.client_configuration
  nodes                = local.talos_ips
  endpoints            = [local.cp_ip]
}

# ── 9. Export du kubeconfig et talosconfig sur disque ─────────────────────────
resource "local_file" "kubeconfig" {
  content         = talos_cluster_kubeconfig.this.kubeconfig_raw
  filename        = "${path.module}/kubeconfig"
  file_permission = "0600"
}

resource "local_file" "talosconfig" {
  content         = data.talos_client_configuration.this.talos_config
  filename        = "${path.module}/talosconfig/talosconfig"
  file_permission = "0600"
}

# ── Outputs ───────────────────────────────────────────────────────────────────
output "kubeconfig_path" {
  value       = local_file.kubeconfig.filename
  description = "Chemin vers le kubeconfig généré"
}

output "talosconfig_path" {
  value       = local_file.talosconfig.filename
  description = "Chemin vers le talosconfig généré"
}

output "cluster_endpoint" {
  value       = "https://${local.cp_ip}:6443"
  description = "Endpoint du cluster Kubernetes"
}
