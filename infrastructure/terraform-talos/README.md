# Infrastructure Terraform — Cluster Talos Linux sur Proxmox

Déploiement entièrement automatisé d'un cluster Kubernetes (Talos Linux) sur Proxmox VE, piloté par Terraform et un pipeline GitLab CI/CD multi-environnements.

---

## a. Contexte et objectifs

Ce module Terraform fait partie du projet fil rouge **Thème Park** (certification RNCP36061 — Administrateur Système DevOps, Datascientest, session mai 2025).

**Objectif** : provisionner, configurer et bootstrapper un cluster Kubernetes à 3 nœuds (1 control plane + 2 workers) sur Proxmox VE, de façon reproductible et sans intervention manuelle après `terraform apply`.

**Environnements couverts** :

| Branche Git | Environnement | Proxmox cible | Workspace Terraform |
|---|---|---|---|
| `dev` | Développement | DataScientest (mutualisé) | `dev` |
| `qualif` | Qualification | DataScientest (mutualisé) | `qualif` |
| `main` | Production | DataScientest (mutualisé) | `prod` |
| `home` | Lab personnel | Proxmox home (192.168.0.96) | `home` |

---

## b. Architecture

### Infrastructure

```
                     ┌─────────────────────────────┐
                     │   Proxmox VE (DataScientest) │
                     │   (dev / qualif / prod)       │
                     └──────────────┬───────────────┘
                                    │ vmbr1 — 192.168.X.0/24
                         ┌──────────┼──────────┐
                         ▼          ▼          ▼
                    talos-cp   talos-w1   talos-w2
                   (control   (worker)   (worker)
                    plane)
```

```
PC local (cyril@e16)
    │  routes /32 via 192.168.0.96
    ▼
Proxmox home — 192.168.0.96 (vmbr0, LAN)
    │  NAT / IP Masquerade (iptables)
    ▼
vmbr1 — 192.168.100.1/24 (réseau interne isolé)
    ├── talos-cp       192.168.100.10  (control plane + etcd)
    ├── talos-worker1  192.168.100.11
    └── talos-worker2  192.168.100.12
```

**Ressources par nœud** : 4 vCPU / 4 Go RAM / 20 Go disque (VirtIO `/dev/vda`)

### Réseau — choix techniques

- **`vmbr1`** : bridge Linux sans bridge-ports (réseau interne NAT), isolé du LAN physique.
- **dnsmasq** : DHCP sur `vmbr1` avec **baux statiques** (MAC → IP fixe). Talos en mode maintenance fait du DHCP pur (ignore cloud-init) — les MACs fixes dans Terraform garantissent des IPs prévisibles dès le premier boot.
- **Routes `/32`** : le PC local dispose d'une interface libvirt (`virbr1`) sur le même sous-réseau. Des routes hôtes `/32` via Proxmox ont priorité sur la route locale `/24`.

---

## c. Structure des fichiers

```
infrastructure/terraform-talos/
├── providers.tf              # Providers : Telmate/proxmox + siderolabs/talos
├── variables.tf              # Déclarations des variables
├── main.tf                   # VMs Proxmox avec MACs fixes
├── proxmox-prep.tf           # Préparation Proxmox : NAT, dnsmasq, route locale
├── talos.tf                  # Secrets Talos, configs, apply, bootstrap, kubeconfig
├── .gitlab-ci.yml            # Pipeline CI/CD (5 stages, 4 branches)
├── .terraform.lock.hcl       # Lock des versions de providers
│
├── terraform/
│   └── env/
│       ├── dev/
│       │   ├── terraform.tfvars   # Variables environnement dev
│       │   └── backend.hcl        # Config backend HTTP GitLab (workspace dev)
│       ├── qualif/
│       │   ├── terraform.tfvars
│       │   └── backend.hcl
│       ├── prod/
│       │   ├── terraform.tfvars
│       │   └── backend.hcl
│       └── home/
│           ├── terraform.tfvars   # Variables Proxmox home
│           └── backend.hcl        # Config backend (workspace home)
│
├── configuration-proxmox.txt      # Commandes setup initial Proxmox (référence)
├── install-terraform.sh           # Script installation Terraform (référence)
│
│   # Générés par Terraform — non commités
├── variables.tfvars               # Secrets locaux (gitignored)
├── talosconfig/talosconfig        # Client config Talos (gitignored)
└── kubeconfig                     # Kubeconfig kubectl (gitignored)
```

---

## d. Prérequis

### Proxmox (une seule fois, avant le premier `terraform apply`)

Ces étapes sont documentées dans `configuration-proxmox.txt`.

1. **Bridge `vmbr1`** — `192.168.100.1/24`, sans bridge-ports
2. **dnsmasq** — `apt install -y dnsmasq` + `/etc/dnsmasq.d/vmbr1.conf` :
   ```
   interface=vmbr1
   dhcp-range=192.168.100.50,192.168.100.200,12h
   dhcp-option=3,192.168.100.1
   dhcp-option=6,1.1.1.1
   ```
3. **Utilisateur Terraform** — token API avec rôle Administrator (datacenter) :
   ```bash
   pveum user add terraform-prov@pve
   pveum role add TerraformRole -privs "..."
   pveum aclmod / -user terraform-prov@pve -role TerraformRole
   pveum user token add terraform-prov@pve terraform --privsep=0
   ```
4. **ISO Talos** — uploader `metal-amd64.iso` (v1.12.2) dans `local:iso/`
5. **Accès SSH root** — clé publique dans `/root/.ssh/authorized_keys` sur Proxmox

### PC local / runner CI

| Outil | Version minimale |
|---|---|
| Terraform | ≥ 1.6 |
| talosctl | v1.12.2 (= version ISO) |
| kubectl | ≥ 1.29 |
| SSH | accès sans mot de passe vers `root@<PROXMOX_HOST>` |

---

## e. Variables et secrets

Les fichiers `terraform.tfvars` de chaque environnement contiennent les variables non-sensibles. Les secrets sont injectés par le pipeline CI/CD via des variables GitLab protégées.

### Variables Terraform principales

| Variable | Description | Exemple |
|---|---|---|
| `pm_api_url` | URL API Proxmox | `https://192.168.0.96:8006/api2/json` |
| `pm_api_token_id` | ID du token API | `terraform-prov@pve!terraform` |
| `pm_api_token_secret` | Secret du token (sensible) | — injecté CI/CD — |
| `instance_count` | Nombre de nœuds | `3` |
| `name` | Noms des VMs | `["talos-cp","talos-w1","talos-w2"]` |
| `ip` | IPs cloud-init | `["ip=192.168.100.10/24,gw=..."]` |
| `clone` | Template à cloner | — selon env — |
| `target_node` | Nœud Proxmox cible | `pve` |
| `storage` | Stockage Proxmox | `local-lvm` |
| `size` | Taille disque (Go) | `20` |
| `ciuser` | Utilisateur cloud-init | `cyril` |
| `cipwd` | Mot de passe (sensible) | — injecté CI/CD — |
| `ssh_key` | Clé publique SSH | `ssh-ed25519 AAAA...` |

### Variables CI/CD GitLab (Settings → CI/CD → Variables)

| Variable | Portée | Description |
|---|---|---|
| `TF_HTTP_PASSWORD` | toutes branches | Token GitLab pour le backend HTTP (Terraform state) |
| `PM_API_TOKEN_SECRET_DEV` | branche `dev` | Token API Proxmox DataScientest (env dev) |
| `PM_API_TOKEN_SECRET_QUALIF` | branche `qualif` | Token API Proxmox DataScientest (env qualif) |
| `PM_API_TOKEN_SECRET_PROD` | branche `main` | Token API Proxmox DataScientest (env prod) |
| `PM_API_TOKEN_SECRET_HOME` | branche `home` | Token API Proxmox home |
| `CIPWD_HASH` | toutes branches | Hash SHA-512 du mot de passe cloud-init |
| `SSH_PRIVATE_KEY` | toutes branches | Clé privée SSH du runner vers Proxmox |
| `SLACK_WEBHOOK_URL` | toutes branches | Webhook pour notifications de déploiement |

---

## f. Pipeline CI/CD

Le fichier `.gitlab-ci.yml` implémente 5 stages déclenchés selon la branche :

```
validate → plan → security → apply → notify
```

| Stage | Rôle | Condition |
|---|---|---|
| `validate` | `terraform validate` + `terraform fmt --check` | toutes branches |
| `plan` | `terraform plan` — génère un artefact de plan | toutes branches |
| `security` | `tfsec` — bloque si sévérité HIGH ou CRITICAL | toutes branches |
| `apply` | `terraform apply` du plan généré | `main` uniquement (ou `home` / `dev` / `qualif` via variable manuelle) |
| `notify` | Notification Slack (succès ou échec) | après `apply` |

**Détection automatique d'environnement** : le pipeline lit la branche courante et charge le bon fichier `terraform/env/<env>/` (backend + tfvars).

| Branche | Environnement | `terraform apply` automatique |
|---|---|---|
| `dev` | dev | non (plan uniquement) |
| `qualif` | qualif | non (plan uniquement) |
| `main` | prod | **oui** — après merge MR uniquement |
| `home` | home | non (plan uniquement) |

> **Règle** : aucun push direct sur `main`. Les déploiements en production passent obligatoirement par une Merge Request approuvée.

---

## g. Déploiement

### Déploiement local (environnement `home`)

```bash
cd infrastructure/terraform-talos/

# Initialiser avec le backend home
terraform init \
  -backend-config=terraform/env/home/backend.hcl \
  -reconfigure

# Vérifier le plan
terraform plan -var-file=terraform/env/home/terraform.tfvars \
               -var="pm_api_token_secret=<SECRET>"

# Déployer (≈ 10-15 minutes)
terraform apply -var-file=terraform/env/home/terraform.tfvars \
                -var="pm_api_token_secret=<SECRET>"
```

Terraform exécute automatiquement dans l'ordre :

1. **`proxmox_prep`** — SSH root sur Proxmox : configure NAT (iptables MASQUERADE) + baux DHCP statiques dnsmasq
2. **`local_route`** — Routes `/32` sur le PC local vers chaque nœud via Proxmox
3. **VMs Proxmox** — 3 VMs créées avec MACs fixes sur `vmbr1`, boot sur ISO Talos
4. **`talos_machine_configuration_apply`** — Envoie la config à chaque nœud (install Talos sur disque + reboot)
5. **`talos_machine_bootstrap`** — Initialise etcd sur le control plane
6. **Export** — Écrit `talosconfig/talosconfig` et `kubeconfig`

```bash
# Vérification post-déploiement
export KUBECONFIG=./kubeconfig
kubectl get nodes -o wide
```

### Déploiement via pipeline (environnements dev / qualif / prod)

Pousser sur la branche correspondante déclenche automatiquement les stages `validate → plan → security`. Le stage `apply` n'est automatique que sur `main` après merge d'une MR.

### Destruction

```bash
terraform destroy -var-file=terraform/env/home/terraform.tfvars \
                  -var="pm_api_token_secret=<SECRET>"
```

> Les règles iptables et baux dnsmasq sur Proxmox ne sont pas supprimés (idempotents, inoffensifs).

---

## h. Difficultés rencontrées et solutions

### 1. Conflit de réseau local (virbr1 vs vmbr1)

**Problème** : Le PC local avait une interface libvirt `virbr1` sur `192.168.100.0/24`. La route système dirigeait le trafic vers cette interface locale au lieu de Proxmox.

**Solution** : Routes hôtes `/32` pour chaque VM (plus spécifiques que `/24`, elles prennent priorité), ajoutées automatiquement par `null_resource.local_route` dans `proxmox-prep.tf`.

---

### 2. IP imprévisible en mode maintenance Talos

**Problème** : En mode maintenance, Talos ignore cloud-init et fait du DHCP pur. Sans contrôle des IPs, Terraform ne peut pas se connecter aux nœuds.

**Solution** : MACs fixes assignées dans Terraform + baux statiques dnsmasq (`dhcp-host=MAC,IP`). `proxmox-prep.tf` configure dnsmasq via SSH *avant* la création des VMs, garantissant des IPs fixes dès le premier boot.

---

### 3. Reboot sur l'ISO après apply-config

**Problème** : Après application de la config, le nœud redémarrait systématiquement sur l'ISO.

**Cause** : Version de l'installer dans le patch (`v1.9.5`) ≠ version de l'ISO (`v1.12.2`). Talos échoue silencieusement et rebote.

**Solution** : Aligner la version de l'installer avec l'ISO :
```hcl
image = "ghcr.io/siderolabs/installer:v1.12.2"
```

---

### 4. Conflit de hostname dans la config Talos

**Problème** : Erreur `static hostname is already set in v1alpha1 config`.

**Cause** : La config de base contient déjà `machine.network.auto: stable`. Ajouter `machine.network.hostname` dans les patches crée un conflit.

**Solution** : Retrait du champ `hostname` des `config_patches` Terraform.

---

### 5. Migration shell → provider natif Talos

**Problème** : L'approche initiale utilisait un `null_resource` avec shell inline pour le bootstrap — fragile (timeouts codés en dur, IPs incorrectes, pas d'idempotence).

**Solution** : Migration vers le provider natif `siderolabs/talos` qui gère apply-config, bootstrap et kubeconfig comme des ressources Terraform avec état géré.

---

## i. Sécurité

- `variables.tfvars` contient des secrets — exclu du dépôt par `.gitignore`
- `kubeconfig` et `talosconfig` sont également exclus du Git
- Les secrets (tokens, mots de passe) sont injectés exclusivement via des variables CI/CD GitLab protégées et masquées
- Les communications Talos utilisent mTLS (certificats générés par `talos_machine_secrets`)
- L'accès SSH aux nœuds est désactivé par design dans Talos (accès via `talosctl` uniquement)
- `tfsec` bloque le pipeline en cas de finding HIGH ou CRITICAL
- Aucun push direct sur `main` (protection de branche + Merge Request obligatoire)
- Le backend HTTP GitLab chiffre le state en transit (HTTPS) — pas de state local dans le dépôt
