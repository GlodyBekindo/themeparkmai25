# Cluster Talos Linux sur Proxmox — Infrastructure as Code

Déploiement entièrement automatisé d'un cluster Kubernetes (Talos Linux) sur un hyperviseur Proxmox, piloté par Terraform.

---

## Vue d'ensemble

Ce Terraform provisionne, configure et bootstrappe un cluster Kubernetes à 3 nœuds (1 control plane + 2 workers) à partir de zéro, sans aucune intervention manuelle post-`terraform apply`.

**Stack utilisée :**

| Composant | Détail |
|---|---|
| Hyperviseur | Proxmox VE 8.x |
| OS des nœuds | Talos Linux v1.12.2 (ISO `metal-amd64`) |
| Orchestration | Kubernetes (via Talos) |
| IaC | Terraform — providers `Telmate/proxmox` + `siderolabs/talos` |
| Réseau interne | `vmbr1` — 192.168.100.0/24, NAT via `vmbr0` |
| DHCP | dnsmasq sur Proxmox avec baux statiques (MAC → IP) |

---

## Architecture réseau

```
PC local (cyril@e16)
    │  routes /32 via 192.168.0.96
    ▼
Proxmox VE — 192.168.0.96 (vmbr0, LAN)
    │  NAT / IP Masquerade (iptables)
    ▼
vmbr1 — 192.168.100.1/24 (réseau interne)
    ├── talos-cp       192.168.100.10  (control plane + etcd)
    ├── talos-worker1  192.168.100.11
    └── talos-worker2  192.168.100.12
```

Chaque nœud : **4 CPU / 4 Go RAM / 20 Go disque (VirtIO `/dev/vda`)**

---

## Fichiers Terraform

```
.
├── providers.tf        # Providers : Telmate/proxmox + siderolabs/talos
├── variables.tf        # Déclarations des variables
├── variables.tfvars    # Valeurs (non commitées — contient des secrets)
├── main.tf             # VMs Proxmox avec MACs fixes
├── proxmox-prep.tf     # Préparation Proxmox : NAT, dnsmasq, route locale
├── talos.tf            # Secrets Talos, configs, apply, bootstrap, kubeconfig
├── .terraform.lock.hcl # Lock des versions de providers
├── talosconfig/
│   └── talosconfig     # Client config Talos (généré par Terraform)
├── kubeconfig          # kubeconfig kubectl (généré par Terraform)
├── configuration-proxmox.txt  # Commandes de setup initial Proxmox (référence)
└── install-terraform.sh       # Script d'installation de Terraform (référence)
```

---

## Prérequis

### Sur Proxmox (une seule fois, avant tout)

Ces étapes sont décrites dans `configuration-proxmox.txt`. Elles ne sont **pas** automatisées par Terraform car elles nécessitent un accès root initial.

1. **Créer le bridge `vmbr1`** — `192.168.100.1/24`, sans bridge-ports (réseau interne isolé)
2. **Installer dnsmasq** — `apt install -y dnsmasq` et configurer `/etc/dnsmasq.d/vmbr1.conf`
3. **Créer l'utilisateur Terraform** — voir `configuration-proxmox.txt` pour les commandes `pveum`
4. **Uploader l'ISO Talos** — `metal-amd64.iso` dans `local:iso/`

### Sur le PC local

- `terraform` ≥ 1.6
- `talosctl` v1.12.2 (doit correspondre à la version de l'ISO)
- `kubectl`
- Accès SSH sans mot de passe vers `root@192.168.0.96` (clé `~/.ssh/id_ed25519`)

---

## Déploiement

```bash
# 1. Initialiser les providers
terraform init

# 2. Vérifier le plan
terraform plan -var-file=variables.tfvars

# 3. Déployer (≈ 10-15 minutes)
terraform apply -var-file=variables.tfvars
```

Terraform exécute automatiquement dans l'ordre :

1. **`proxmox_prep`** — SSH root sur Proxmox : configure NAT (iptables) + baux DHCP statiques dans dnsmasq (MAC → IP fixe)
2. **`local_route`** — Ajoute des routes `/32` sur le PC local vers chaque nœud via Proxmox
3. **VMs Proxmox** — 3 VMs créées avec MACs fixes sur `vmbr1`, boot sur ISO Talos
4. **`talos_machine_configuration_apply`** — Envoie la configuration machine à chaque nœud en mode maintenance ; les nœuds installent Talos sur disque et redémarrent
5. **`talos_machine_bootstrap`** — Initialise etcd sur le control plane
6. **Export** — Écrit `talosconfig/talosconfig` et `kubeconfig` sur disque

```bash
# Après le apply
export KUBECONFIG=./kubeconfig
kubectl get nodes -o wide
```

---

## Détruire le cluster

```bash
terraform destroy -var-file=variables.tfvars
```

> Les règles iptables et les baux dnsmasq sur Proxmox ne sont pas supprimés automatiquement (opérations idempotentes, inoffensives si laissées en place).

---

## Difficultés rencontrées

### 1. Conflit de réseau sur le PC local

**Problème** : Le PC local disposait d'une interface `virbr1` (libvirt) sur le même sous-réseau `192.168.100.0/24`. La route système pointait vers cette interface locale au lieu de Proxmox, rendant les nœuds injoignables depuis Terraform.

**Solution** : Remplacement de la route réseau `/24` par des routes hôtes `/32` pour chaque VM (plus spécifiques, elles prennent priorité sur la route libvirt).

---

### 2. IP inconnue en mode maintenance Talos

**Problème** : En mode maintenance, Talos ignore `cloud-init` et fait du DHCP pur. L'IP d'un nœud n'est donc pas prévisible, ce qui empêche Terraform de s'y connecter automatiquement.

**Solution** : Attribution de MACs fixes à chaque VM dans Terraform + baux statiques dans dnsmasq (`dhcp-host=MAC,IP`). Dnsmasq est configuré par Terraform via SSH avant la création des VMs, garantissant que chaque nœud reçoit toujours la même IP dès son premier boot.

---

### 3. Nœud qui rebote sur l'ISO après `apply-config`

**Problème** : Après application de la config Talos, le nœud redémarrait systématiquement sur l'ISO au lieu de booter l'installation sur disque.

**Cause** : L'image installer spécifiée dans le patch de config (`v1.9.5`) ne correspondait pas à la version de l'ISO en cours d'exécution (`v1.12.2`). Talos échoue silencieusement lors du téléchargement de l'installer et rebote.

**Solution** : Aligner la version de l'image installer avec celle du client `talosctl` :
```hcl
image = "ghcr.io/siderolabs/installer:v1.12.2"
```

---

### 4. Conflit de hostname dans la config Talos

**Problème** : Erreur `static hostname is already set in v1alpha1 config` lors de l'`apply-config`.

**Cause** : La config de base générée par Talos contenait déjà `machine.network.auto: stable` (hostname auto-généré). Le `config_patches` Terraform tentait d'y ajouter un `machine.network.hostname` statique — les deux champs s'excluent mutuellement.

**Solution** : Retrait du champ `hostname` du `config_patches` Terraform.

---

### 5. `null_resource` bootstrap dans le `main.tf`

**Problème** : La première approche utilisait un `null_resource` avec un script shell inline dans `main.tf` pour le bootstrap. Cette méthode était fragile (timeouts codés en dur, IPs incorrectes, pas d'idempotence).

**Solution** : Migration vers le provider natif `siderolabs/talos` qui gère nativement l'apply-config, le bootstrap, et l'export du kubeconfig comme des ressources Terraform à part entière, avec état géré.

---

## Variables principales

| Variable | Description |
|---|---|
| `pm_api_url` | URL de l'API Proxmox |
| `pm_api_token_id` | ID du token API Terraform |
| `pm_api_token_secret` | Secret du token API (sensible) |
| `instance_count` | Nombre de VMs (3 par défaut) |
| `name` | Noms des VMs |
| `ip` | IPs statiques au format cloud-init |
| `size` | Taille disque en Go |

Copier `variables.tfvars.example` (à créer) et adapter à votre environnement.

---

## Notes de sécurité

- `variables.tfvars` contient des secrets (token API, hash de mot de passe) — exclu du dépôt Git par `.gitignore`
- `kubeconfig` et `talosconfig/talosconfig` sont également exclus du Git
- Les communications Talos utilisent mTLS (certificats générés par `talos_machine_secrets`)
- L'accès SSH aux nœuds est désactivé par design dans Talos (accès via `talosctl` uniquement)
