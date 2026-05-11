# ── Connexion Proxmox ──────────────────────────────────────
variable "proxmox_endpoint" {
  description = "URL API Proxmox  ex: https://192.168.1.100:8006/"
  type        = string
}
variable "proxmox_user" {
  description = "Utilisateur Proxmox  ex: terraform@pve"
  type        = string
}
variable "proxmox_password" {
  description = "Mot de passe Proxmox"
  type        = string
  sensitive   = true
}
variable "proxmox_node" {
  description = "Nom du nœud Proxmox  ex: pve"
  type        = string
  default     = "pve"
}

# ── VMs ────────────────────────────────────────────────────
variable "vm_count" {
  description = "Nombre de VMs à créer"
  type        = number
  default     = 3
}
variable "vm_id_start" {
  description = "ID Proxmox de la première VM"
  type        = number
  default     = 100
}
variable "vm_name_prefix" {
  description = "Préfixe du nom des VMs"
  type        = string
  default     = "debian"
}

variable "vm_cores" {
  description = "Variable legacy conservée pour compatibilité"
  type        = number
  default     = 2
}

variable "vm_memory" {
  description = "Variable legacy conservée pour compatibilité"
  type        = number
  default     = 4096
}

variable "vm_disk_gb" {
  description = "Variable legacy conservée pour compatibilité"
  type        = number
  default     = 20
}

# ── Sizing Kubernetes conforme au cahier des charges ─────────

variable "master_cores" {
  description = "CPU du noeud master/control-plane Kubernetes"
  type        = number
  default     = 2
}

variable "master_memory" {
  description = "RAM du noeud master/control-plane Kubernetes en MiB"
  type        = number
  default     = 4096
}

variable "master_disk_gb" {
  description = "Disque du noeud master/control-plane Kubernetes en Go"
  type        = number
  default     = 100
}

variable "worker_cores" {
  description = "CPU des noeuds workers Kubernetes"
  type        = number
  default     = 4
}

variable "worker_memory" {
  description = "RAM des noeuds workers Kubernetes en MiB"
  type        = number
  default     = 8192
}

variable "worker_disk_gb" {
  description = "Disque des noeuds workers Kubernetes en Go"
  type        = number
  default     = 300
}

# ── Réseau ─────────────────────────────────────────────────
variable "vm_ip_base" {
  description = "3 premiers octets de l'IP  ex: 192.168.1"
  type        = string
}
variable "vm_ip_start" {
  description = "4e octet de la première VM  ex: 11"
  type        = number
  default     = 11
}
variable "vm_gateway" {
  description = "Passerelle par défaut"
  type        = string
}
variable "vm_dns" {
  description = "Serveur DNS"
  type        = string
  default     = "1.1.1.1"
}

# ── Cloud-Init ─────────────────────────────────────────────
variable "ssh_user" {
  description = "Nom d'utilisateur créé dans la VM"
  type        = string
  default     = "debian"
}
variable "ssh_public_key" {
  description = "Clé SSH publique  ex: ssh-ed25519 AAAA..."
  type        = string
}
variable "vm_password_hash" {
  description = "Hash SHA512 du mot de passe (généré avec : python3 -c \"import crypt; print(crypt.crypt('MonMotDePasse', crypt.mksalt(crypt.METHOD_SHA512)))\")"
  type        = string
  sensitive   = true
}
variable "proxmox_ssh_private_key" {
  description = "Clé privée SSH Proxmox injectée par GitLab CI depuis la variable File PROXMOX_SSH_PRIVATE_KEY"
  type        = string
  sensitive   = true
  default     = ""
}