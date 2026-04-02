# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

This is the **"Thème Park" DevOps fil rouge project** for Datascientest's RNCP36061 "Administrateur Système DevOps" certification (session: Continu DEVOPS - Mai 2025). It covers infrastructure-as-code, Kubernetes deployment on Proxmox, CI/CD pipelines, and a report generation tool.

## Repository Structure

- **Root `main.tf` / `providers.tf` / `variables.tf`**: Legacy Terraform config using `Telmate/proxmox` provider (v3.0.2-rc04) and Talos Linux ISO — kept for reference.
- **`infrastructure/terraform-proxmox/`**: Active Terraform code using `bpg/proxmox` provider. Deploys N Debian VMs via cloud-init clone from template ID 9999.
- **`rapport/`**: Python virtual environment (Python 3.14) with a report generation tool.
  - `md_to_pdf.py`: Converts `README.md` (the project document) into personalized PDFs for each team member.
  - `variants.json`: Substitution variables per team member (name, email, output filename).
  - `output/`: Generated PDFs land here.

## Terraform — Infrastructure

Two separate Terraform configurations exist:

**Root (legacy, Talos-based):** Uses `Telmate/proxmox` provider, boots VMs from `metal-amd64.iso`.

**`infrastructure/terraform-proxmox/` (active, Debian-based):** Uses `bpg/proxmox` provider. Requires a Proxmox template VM at ID 9999 (Debian 12 cloud image). Variables are supplied via `terraform.tfvars`.

```bash
cd infrastructure/terraform-proxmox/
terraform init
terraform plan
terraform apply
```

Sensitive variables (`proxmox_password`, `vm_password_hash`) must be set — never committed. Generate the password hash with:
```bash
python3 -c "import crypt; print(crypt.crypt('MonMotDePasse', crypt.mksalt(crypt.METHOD_SHA512)))"
```

## Report Generation

The `rapport/` directory is a Python venv. Activate it before running the script:

```bash
cd rapport/
source bin/activate
pip install markdown weasyprint   # first time only

# Generate all PDFs (reads ../README.md + variants.json → output/)
python md_to_pdf.py

# Custom paths
python md_to_pdf.py --template ../README.md --variants variants.json --output output/
```

Placeholders in `README.md` use `{{VARIABLE_NAME}}` syntax; keys are defined in `variants.json` per team member. The `"output"` key in each variant entry specifies the PDF filename.

## Proxmox Prerequisites (one-time setup)

Before running Terraform, the Proxmox node needs:
1. A `vmbr1` Linux bridge (`192.168.100.1/24`) with IP forwarding and NAT via iptables.
2. `dnsmasq` configured for DHCP on `vmbr1`.
3. A Terraform API user with Administrator role at datacenter level.
4. Template VM 9999 built from the Debian 12 cloud image (see comments in `infrastructure/terraform-proxmox/main.tf`).

## Project Phases

The README tracks 6 phases: Scoping → Infrastructure → Data → CI/CD → Observability → Demo/Defense (week of 2026-06-30).
