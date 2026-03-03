# Terraform — 3 VMs Debian sur Proxmox

Déploie 3 VMs Debian 12 sur Proxmox via Cloud-Init avec IP fixe et clé SSH.

## Prérequis sur Proxmox (une seule fois)

### 1. Télécharger et préparer l'image Debian

```bash
wget -O /tmp/debian.qcow2 \
  https://cloud.debian.org/images/cloud/bookworm/latest/debian-12-genericcloud-amd64.qcow2

qemu-img convert -f qcow2 -O raw \
  /tmp/debian.qcow2 /var/lib/vz/images/debian-12-genericcloud-amd64.raw

rm /tmp/debian.qcow2
```

### 2. Créer le template Proxmox

```bash
qm create 9999 --name debian-template
qm importdisk 9999 /var/lib/vz/images/debian-12-genericcloud-amd64.raw vmdata
qm set 9999 --scsi0 vmdata:vm-9999-disk-0 --boot order=scsi0
qm set 9999 --serial0 socket --vga serial0
qm set 9999 --agent enabled=1
qm template 9999
```

### 3. Créer l'utilisateur Terraform

```bash
pveum user add terraform@pve --password "VotreMotDePasse"
pveum role add TerraformRole -privs \
  "VM.Allocate VM.Audit VM.Clone VM.Config.CDROM VM.Config.CPU \
   VM.Config.Cloudinit VM.Config.Disk VM.Config.HWType VM.Config.Memory \
   VM.Config.Network VM.Config.Options VM.Monitor VM.PowerMgmt \
   Datastore.Allocate Datastore.AllocateSpace Datastore.AllocateTemplate \
   Datastore.Audit SDN.Use Sys.Audit Sys.Modify"
pveum aclmod / -user terraform@pve -role TerraformRole
```

### 4. Configurer l'accès SSH pour Terraform

```bash
# Sur votre machine locale
ssh-keygen -t ed25519 -f ~/.ssh/terraform_proxmox -N ""
ssh-copy-id -i ~/.ssh/terraform_proxmox.pub root@<IP_PROXMOX>
```

### 5. Activer les snippets sur le stockage local

```bash
pvesm set local --content iso,snippets,backup,images,rootdir
```

---

## Déploiement

```bash
# Adapter terraform.tfvars à votre environnement
cp terraform.tfvars.example terraform.tfvars
vim terraform.tfvars

# Déployer
terraform init
terraform plan
terraform apply
```

Connexion SSH après déploiement :
```bash
ssh cyril@62.210.88.11   # ou avec le mot de passe : Debian2025!
ssh cyril@62.210.88.12
ssh cyril@62.210.88.13
```

## Destruction

```bash
terraform destroy
```
