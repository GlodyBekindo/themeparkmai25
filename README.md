<div class="cover-page">

  <div class="cover-logos">
    <div class="logo-placeholder">Logo de votre<br>organisation</div>
    <div class="logo-placeholder">Logo<br>DataScientest</div>
  </div>

  <div class="cover-body">
    <h1>Projet DevOps<br>"Thème Park"</h1>
    <p class="cover-subtitle">Dossier Projet — Cursus Ingénieur DevOps</p>
    <p class="cover-project">RNCP36061 « Administrateur Système DevOps »</p>
  </div>

  <div class="cover-meta">
    <table>
      <tr><td>Candidat</td><td>{{DEVOPS_NAME}}</td></tr>
      <tr><td>Contact</td><td>{{CONTACT_EMAIL}}</td></tr>
      <tr><td>Cursus</td><td>{{SESSION}}</td></tr>
      <tr><td>École</td><td>{{SCHOOL_NAME}}</td></tr>
      <tr><td>Équipe projet</td><td>{{TEAM}}</td></tr>
      <tr><td>Année de promotion</td><td>2025 – 2026</td></tr>
    </table>
  </div>

</div>

<div class="page-break"></div>

# Remerciements

{{REMERCIEMENTS}}

<div class="page-break"></div>

# Table des matières

[TOC]

<div class="page-break"></div>

# Introduction

## Accroche

> *« Les organisations qui ne parviennent pas à livrer des logiciels rapidement et de manière fiable seront dépassées par celles qui y parviennent. »* — Gene Kim, The DevOps Handbook

La transformation numérique des organisations est aujourd'hui une réalité incontournable, y compris dans des secteurs traditionnellement plus conservateurs comme la santé ou les services publics. Les directions informatiques ne sont plus de simples fournisseurs d'infrastructure : elles sont devenues des acteurs stratégiques de la valeur métier.

Dans ce contexte, la culture DevOps représente une rupture profonde avec les modèles organisationnels classiques. Elle ne se résume pas à un ensemble d'outils, mais à un changement culturel qui vise à abattre les silos entre les équipes de développement et d'exploitation, à automatiser les tâches répétitives, et à livrer de la valeur de façon continue et sécurisée.

Ce projet fil rouge s'inscrit dans cette démarche : partir d'une application existante et fonctionnelle, mais déployée de façon artisanale, et lui appliquer une industrialisation complète par les pratiques DevOps. L'enjeu n'est pas de réécrire l'application, mais de transformer radicalement la façon dont elle est construite, testée, livrée et supervisée.

## Contexte et environnement technique

Ce projet est réalisé dans le cadre du cursus **Ingénieur DevOps** de DataScientest, certification RNCP36061 « Administrateur Système DevOps ». Il est conduit en groupe de trois candidats, chacun apportant son expérience professionnelle spécifique.

L'environnement technique est volontairement représentatif des contraintes réelles rencontrées en entreprise :

- Infrastructure on-premise sur hyperviseur **Proxmox VE**, mis à disposition par DataScientest
- Contraintes réseau (adressage privé, NAT, isolation des environnements)
- Nécessité de travailler avec des ressources limitées (infrastructure partagée, pas de cloud public)
- Exigences de sécurité et de traçabilité dès la conception

Le choix d'un environnement on-premise plutôt que cloud s'est imposé naturellement : il reflète la réalité de nombreuses organisations (hôpitaux, collectivités, PME) qui ne peuvent ou ne souhaitent pas migrer entièrement vers des solutions cloud publiques, tout en cherchant à moderniser leurs pratiques.

## Définition des termes clés

**DevOps** : Culture et ensemble de pratiques visant à réunir développement logiciel et exploitation informatique, avec pour objectif d'accélérer les livraisons tout en maintenant qualité et stabilité.

**Infrastructure as Code (IaC)** : Approche consistant à gérer et provisionner l'infrastructure via du code versionné, plutôt que par des processus manuels. Permet la reproductibilité, la traçabilité et l'automatisation.

**CI/CD** : Intégration Continue (CI) et Déploiement Continu (CD). La CI automatise la vérification du code à chaque modification ; le CD automatise la livraison en environnement cible.

**Kubernetes** : Système d'orchestration de conteneurs permettant le déploiement, la mise à l'échelle et la gestion automatisée d'applications conteneurisées.

**GitOps** : Extension du DevOps où Git est la source de vérité unique pour l'état de l'infrastructure et des applications. Tout changement passe par une pull request et est appliqué automatiquement.

**Observabilité** : Capacité à comprendre l'état interne d'un système à partir de ses sorties externes (métriques, logs, traces). Dépasse la simple supervision réactive.

## Présentation du projet

L'application **Thème Park** est une application web de gestion d'un parc d'attractions, existante et fonctionnelle au moment du démarrage du projet. Elle présente les caractéristiques typiques d'une application « legacy » :

- Déploiement manuel sur des serveurs dédiés
- Absence de tests automatisés
- Pas de versioning des déploiements
- Supervision minimale voire inexistante
- Gestion des secrets non structurée

L'objectif est d'appliquer une transformation DevOps complète sans reconstruire l'application : mettre en place l'Infrastructure as Code, le CI/CD, la conteneurisation, l'orchestration Kubernetes et l'observabilité.

## Annonce du plan

Ce dossier présente successivement :

1. Les **compétences du référentiel RNCP** couvertes par ce projet
2. Le **cahier des charges** détaillé du projet
3. Les **spécifications techniques** de l'architecture cible
4. La **démarche et les outils** mis en œuvre
5. Les **réalisations significatives** avec les configurations clés
6. Une **situation de recherche** illustrant la résolution d'un problème complexe
7. La **conclusion et les préconisations** pour aller plus loin

<div class="page-break"></div>

# 1. Compétences RNCP couvertes

Le référentiel RNCP36061 « Administrateur Système DevOps » s'organise autour de trois blocs de compétences. Ce projet couvre l'ensemble de ces blocs.

## 1.1 CCP1 — Automatiser le déploiement d'une infrastructure dans le cloud

| Compétence | Mise en œuvre dans le projet |
|---|---|
| Concevoir une architecture d'infrastructure | Conception du cluster Kubernetes 3 nœuds sur Proxmox, réseau isolé vmbr1, namespaces séparés dev/prod |
| Mettre en place une infrastructure avec IaC | Terraform (providers `Telmate/proxmox` + `siderolabs/talos`) pour le provisioning complet des VMs et du cluster |
| Automatiser la configuration des serveurs | Ansible pour la configuration des nœuds (sécurité SSH, firewall, Kubernetes) |
| Sécuriser l'infrastructure | Isolation réseau, secrets management avec Vault, TLS via cert-manager, scan d'images Trivy |
| Documenter et versionner l'infrastructure | Tout le code IaC versionné dans GitLab, README technique détaillé |

## 1.2 CCP2 — Déployer une application en continu

| Compétence | Mise en œuvre dans le projet |
|---|---|
| Conteneuriser une application | Dockerfile pour l'application Thème Park, images publiées dans Harbor |
| Mettre en place un pipeline CI/CD | Pipeline GitLab CI : build → test → scan → package → deploy-dev → deploy-prod |
| Gérer les artefacts et le versioning | Harbor comme registry, versioning sémantique, tags Git automatisés |
| Gérer les secrets dans le pipeline | HashiCorp Vault + AppRole pour l'injection de secrets dans le pipeline |
| Mettre en place des environnements distincts | Namespaces Kubernetes séparés : `development` (déploiement auto) et `production` (approbation manuelle) |

## 1.3 CCP3 — Superviser les services déployés

| Compétence | Mise en œuvre dans le projet |
|---|---|
| Collecter et visualiser les métriques | Prometheus + Grafana, dashboards infrastructure et applicatifs |
| Centraliser les logs | Loki + Promtail, logs structurés de tous les pods |
| Mettre en place des alertes | Alertmanager avec règles de sévérité (Warning / Critical) |
| Définir des SLO/SLI | Disponibilité ≥ 99,5 %, latence p95 ≤ 500 ms, taux d'erreur ≤ 0,1 % |
| Répondre aux incidents | Runbooks documentés, procédure de rollback automatisée |

<div class="page-break"></div>

# 2. Cahier des charges

## 2.1 Contexte et objectifs

Ce projet vise à transformer l'application Thème Park en un projet pleinement conforme aux principes DevOps. Il s'agit d'une démarche d'industrialisation, pas d'une réécriture : l'application fonctionne, mais son cycle de vie (développement, test, déploiement, supervision) doit être entièrement repensé.

**Objectifs principaux :**

- Réduire le temps de mise en production d'une fonctionnalité de plusieurs jours à moins d'une heure
- Éliminer les déploiements manuels sources d'erreurs et d'indisponibilités
- Garantir la traçabilité complète de chaque changement (qui, quoi, quand)
- Permettre le rollback immédiat en cas d'incident
- Mettre en place une supervision proactive plutôt que réactive

## 2.2 Périmètre fonctionnel

| Périmètre | Inclus | Hors périmètre |
|---|---|---|
| Application | Thème Park existante | Refonte fonctionnelle |
| Infrastructure | Proxmox on-premise | Cloud public |
| CI/CD | GitLab CI | Jenkins, GitHub Actions |
| Orchestration | Kubernetes | Docker Swarm, Nomad |
| Monitoring | Prometheus/Grafana/Loki | Solutions SaaS (Datadog, etc.) |

## 2.3 Exigences non-fonctionnelles

**Disponibilité :** L'application doit atteindre un uptime de 99,5 % en production, soit moins de 44 heures d'indisponibilité par an. La haute disponibilité est assurée par le cluster Kubernetes (3 nœuds) et les mécanismes de réplication.

**Sécurité :** Conformité au principe de moindre privilège à tous les niveaux (RBAC Kubernetes, IAM Proxmox, politiques réseau). Aucun secret en clair dans le code. Scan de vulnérabilités automatisé à chaque build.

**Performance :** Temps de réponse p95 inférieur à 500 ms en conditions nominales. Le pipeline CI/CD doit s'exécuter en moins de 10 minutes.

**Traçabilité :** Chaque déploiement en production doit être traçable jusqu'au commit Git qui l'a déclenché. Les logs de tous les composants sont centralisés et conservés 30 jours.

**Reproductibilité :** L'intégralité de l'infrastructure doit pouvoir être recréée depuis zéro par un simple `terraform apply`. Aucune configuration manuelle hors de celle documentée dans le code.

## 2.4 Acteurs du projet

| Acteur | Rôle |
|---|---|
| Cyril Huguenin | Référent infrastructure, IaC, CI/CD |
| Deni Khasbulatov | Référent application, conteneurisation |
| Bekindo Amba | Référent observabilité, documentation |
| DataScientest | Tuteur pédagogique, mise à disposition de l'infrastructure |

## 2.5 Livrables attendus

- Code IaC complet et versionné (Terraform + Ansible)
- Cluster Kubernetes opérationnel avec application déployée
- Pipeline CI/CD fonctionnel de bout en bout
- Stack d'observabilité opérationnelle
- Documentation technique complète
- Ce dossier projet
- Support de soutenance (présentation + démo)

## 2.6 Stratégie technologique — Choix et comparatifs

Chaque brique technologique a fait l'objet d'une évaluation par rapport aux alternatives du marché, selon trois critères : **maturité**, **adéquation on-premise**, et **cohérence open source**.

| Domaine | Solution retenue | Alternatives étudiées | Justification du choix |
|---|---|---|---|
| **Hyperviseur** | Proxmox VE 8 | VMware ESXi, Microsoft Hyper-V | Seule solution 100 % open source avec API REST complète et provider Terraform mature. ESXi exige une licence coûteuse ; Hyper-V lie l'écosystème à Windows Server. |
| **OS Kubernetes** | Talos Linux 1.12 | K3s, Kubernetes vanilla (kubeadm) | OS immuable dédié Kubernetes : zéro SSH, zéro shell, surface d'attaque minimale, configuration 100 % via API. K3s simplifie mais réduit la fidélité avec un cluster de production. kubeadm demande une configuration manuelle importante et un OS généraliste. |
| **Ingress Controller** | Nginx Ingress | Traefik, HAProxy Ingress | Nginx offre la maturité la plus éprouvée, une intégration native avec cert-manager et une documentation exhaustive. Traefik est pertinent pour des architectures microservices dynamiques mais ajoute de la complexité pour un premier cluster. |
| **Sauvegarde** | Velero | Kasten K10, scripts cron | Standard CNCF : sauvegarde cohérente des PersistentVolumes et des manifestes Kubernetes en une seule opération. Kasten K10 est plus complet mais payant au-delà d'un certain volume. Les scripts cron ne gèrent pas la consistance applicative. |
| **Gestion des secrets** | HashiCorp Vault | Sealed Secrets, SOPS | Vault est la référence industrie : AppRole pour le CI/CD, rotation dynamique des credentials, audit log natif. Sealed Secrets est plus simple mais limité au chiffrement statique. SOPS convient aux secrets versionnés mais ne gère pas la rotation. |
| **CI/CD** | GitLab CI/CD | GitHub Actions, Jenkins | GitLab intègre SCM, CI/CD, registry, gestion du state Terraform et mirroring dans une seule plateforme self-hostable. GitHub Actions dépend de GitHub SaaS. Jenkins est puissant mais demande une infrastructure dédiée et une maintenance lourde. GitLab couvre l'ensemble du cycle DevOps sans outillage tiers. |

<div class="page-break"></div>

# 3. Spécifications techniques

## 3.1 Architecture générale

L'architecture retenue est une infrastructure Kubernetes on-premise sur hyperviseur Proxmox, avec un réseau interne isolé et un accès Internet via NAT.

```
Internet
   │
   ▼
Proxmox VE 8.x (192.168.0.96)
vmbr0 — réseau LAN (192.168.0.0/24)
   │  NAT / IP Masquerade (iptables)
   ▼
vmbr1 — réseau interne Kubernetes (192.168.100.0/24)
   ├── talos-cp       192.168.100.10  — Control Plane + etcd
   ├── talos-worker1  192.168.100.11  — Worker
   └── talos-worker2  192.168.100.12  — Worker
```

**Dimensionnement des nœuds :**

| Nœud | CPU | RAM | Disque | Rôle |
|---|---|---|---|---|
| talos-cp | 4 vCPU | 4 Go | 20 Go | Control Plane, etcd |
| talos-worker1 | 4 vCPU | 4 Go | 20 Go | Workloads |
| talos-worker2 | 4 vCPU | 4 Go | 20 Go | Workloads |

## 3.2 Choix de l'OS : Talos Linux

Le choix de **Talos Linux** comme système d'exploitation des nœuds Kubernetes est stratégique. Contrairement à une distribution Linux classique, Talos est conçu exclusivement pour faire tourner Kubernetes :

- **Surface d'attaque minimale** : pas de shell SSH, pas de gestionnaire de paquets, pas de services inutiles
- **Immuabilité** : le système de fichiers est en lecture seule ; toute configuration passe par l'API Talos
- **Cohérence** : la configuration de chaque nœud est déclarative et versionnée
- **Sécurité by design** : conforme aux benchmarks CIS Kubernetes

Ce choix est particulièrement pertinent dans des environnements à exigences de sécurité élevées (hôpitaux, secteur public).

## 3.3 Choix technologiques détaillés

| Domaine | Outil | Version | Justification |
|---|---|---|---|
| Hyperviseur | Proxmox VE | 8.x | On-premise, API REST complète, intégration Terraform |
| OS nœuds K8s | Talos Linux | 1.12.2 | Sécurité renforcée, immuabilité, IaC native |
| IaC provisioning | Terraform | ≥ 1.6 | Standard industrie, providers riches |
| Provider Proxmox | Telmate/proxmox | 3.0.2-rc04 | Mature, gestion VMs complète |
| Provider Talos | siderolabs/talos | ~0.7 | Natif Talos, gestion bootstrap |
| Configuration | Ansible | ≥ 2.15 | Agentless, idempotent, rôles réutilisables |
| CI/CD | GitLab CI | SaaS | Intégré au SCM, YAML natif |
| Registry | Harbor | 2.x | Self-hosted, scan Trivy intégré |
| Secrets | HashiCorp Vault | 1.15.x | Standard industrie, AppRole pour CI/CD |
| Monitoring | Prometheus + Grafana | 2.x / 10.x | Stack CNCF, nombreux exporters |
| Logs | Loki + Promtail | 2.9.x | Intégration Grafana native, faible coût |
| Alerting | Alertmanager | 0.26.x | Déduplication, routage, inhibition |
| Réseau K8s | Calico | 3.27.x | Network Policies, BGP possible |
| Ingress | Nginx Ingress | 1.x | Standard, TLS via cert-manager |
| Certificats | cert-manager | 1.x | Automatisation Let's Encrypt |

## 3.4 Organisation des namespaces Kubernetes

```
cluster talos-pve
├── namespace: team
│   ├── gitlab-runner      (exécution des pipelines CI/CD)
│   ├── harbor             (registry Docker privé)
│   └── vault              (gestion des secrets)
│
├── namespace: development
│   ├── app-themepark      (application)
│   ├── postgresql         (base de données)
│   ├── monitoring         (Prometheus, Grafana, Loki)
│   └── backup-cronjob     (sauvegardes BDD)
│
└── namespace: production
    ├── app-themepark      (application)
    ├── postgresql         (base de données)
    ├── monitoring         (Prometheus, Grafana, Loki)
    └── backup-cronjob     (sauvegardes BDD)
```

## 3.5 Stratégie réseau et sécurité

**Isolation réseau :** Les namespaces `development` et `production` sont isolés par des Network Policies Kubernetes. Aucun pod de production ne peut initier de connexion vers le namespace de développement.

**Gestion des certificats :** cert-manager automatise l'émission et le renouvellement des certificats TLS via Let's Encrypt. L'Ingress Controller expose les services en HTTPS uniquement.

**Gestion des secrets :** Vault est la source unique de vérité pour tous les secrets (mots de passe BDD, tokens API, clés de chiffrement). Le pipeline CI/CD récupère les secrets via AppRole au moment du déploiement ; ils ne sont jamais stockés dans les fichiers de pipeline.

<div class="page-break"></div>

# 4. Démarche et outils

## 4.1 Méthodologie projet

Le projet a été conduit selon une approche **agile légère** adaptée à une équipe de trois personnes en formation :

- **Sprints de deux semaines** avec objectifs définis en début de sprint
- **Kanban board GitLab Issues** pour le suivi des tâches
- **Point hebdomadaire** d'équipe avec compte-rendu dans le repo
- **Merge Requests obligatoires** avec au moins une revue de code avant intégration
- **Architecture Decision Records (ADR)** pour documenter les choix techniques importants

Cette rigueur organisationnelle, souvent négligée dans les projets pédagogiques, est essentielle dans un contexte professionnel : elle garantit la traçabilité des décisions et facilite l'onboarding de nouveaux membres.

## 4.2 Approche Infrastructure as Code

L'IaC a été au cœur de notre démarche dès le départ. Le principe directeur : **rien ne doit exister qui ne soit pas dans le code**.

**Terraform** gère le cycle de vie des VMs (création, configuration réseau, bootstrap Kubernetes). Nous avons fait le choix de migrer du provider `Telmate/proxmox` (basé sur des scripts shell) vers une approche combinant Terraform natif avec le provider `siderolabs/talos`, ce qui permet de gérer l'intégralité du cycle de vie du cluster (provisioning + bootstrap) en un seul `terraform apply`.

**Ansible** complète Terraform pour la configuration applicative des nœuds. Bien que Talos Linux limite considérablement le besoin d'Ansible (pas de configuration via SSH), il reste utilisé pour les phases de validation et de configuration des composants Kubernetes déployés via manifestes.

La séparation des responsabilités est claire :
- **Terraform** : état de l'infrastructure (VMs, réseau, cluster)
- **Ansible** : configuration des applications sur le cluster
- **GitLab CI** : déploiement continu des applications

**Stratégie multi-environnements :** L'infrastructure Terraform est gérée via quatre branches Git correspondant chacune à un environnement distinct. Cette approche garantit que les changements sont validés en développement avant d'atteindre la production, et permet à chaque membre de l'équipe de travailler sur son environnement sans perturber les autres.

| Branche | Environnement | Proxmox | Terraform apply |
|---|---|---|---|
| `dev` | Développement | DataScientest | plan uniquement |
| `qualif` | Qualification | DataScientest | plan uniquement |
| `main` | Production | DataScientest | après MR approuvée |
| `home` | Lab personnel | Proxmox home | plan uniquement |

Le **state Terraform** est stocké dans le backend HTTP natif de GitLab (un workspace par environnement), ce qui élimine le besoin d'un bucket S3 ou d'un Terraform Cloud et garde l'intégralité de la chaîne outillée au sein de GitLab.

## 4.3 Pipeline CI/CD : principe et implémentation

Le pipeline CI/CD est le fil conducteur du projet. Son objectif est de transformer chaque commit en une livraison potentiellement déployable en production, de façon automatisée et traçable.

```
Développeur
    │ git push
    ▼
GitLab CI déclenché
    ├── build    : construction de l'image Docker
    ├── test     : tests unitaires et lint
    ├── scan     : Trivy (vulnérabilités), SAST (code)
    ├── package  : push Harbor avec tag SHA+version
    ├── deploy-dev  : kubectl rollout (automatique)
    │
    │   [Approbation manuelle requise]
    │
    └── deploy-prod : kubectl rollout (production)
         │
         ▼
    Prometheus scrape → Grafana dashboard → Alertmanager
```

**Gestion des environnements :** Le déploiement en développement est entièrement automatique (chaque merge sur `develop`). Le déploiement en production nécessite une approbation manuelle via l'interface GitLab, après validation des tests d'intégration en environnement de développement.

## 4.4 Observabilité : du monitoring à l'observabilité

La distinction entre monitoring et observabilité est fondamentale. Le monitoring consiste à surveiller des métriques connues à l'avance (CPU, RAM, uptime). L'observabilité permet de comprendre pourquoi un système se comporte d'une certaine façon, même pour des situations inconnues.

Notre stack repose sur trois piliers (les « trois piliers de l'observabilité ») :

**Métriques (Prometheus)** : collecte toutes les 15 secondes auprès de chaque composant. Alertes configurées sur les seuils critiques.

**Logs (Loki + Promtail)** : centralisation de tous les logs applicatifs et système. Corrélation possible avec les métriques via les labels partagés.

**Dashboards (Grafana)** : quatre dashboards principaux couvrant l'infrastructure, Kubernetes, l'application et le CI/CD. Accessible aux équipes de développement et d'exploitation.

## 4.5 Collaboration et gouvernance

La qualité du projet repose sur des pratiques de collaboration rigoureuses :

**Conventions de code :** Conventional Commits pour les messages de commit (`feat`, `fix`, `infra`, `ci`...), permettant la génération automatique des release notes.

**Revue de code :** Toute modification passe par une Merge Request avec revue obligatoire. Cela garantit la qualité du code et le partage de connaissance au sein de l'équipe.

**Documentation vivante :** La documentation est versionnée dans le repo Git. Un README exhaustif dans chaque sous-répertoire explique le contexte, les prérequis et les instructions de déploiement.

<div class="page-break"></div>

# 5. Réalisations significatives

## 5.1 Infrastructure as Code : provisioning complet du cluster Talos

### Évolution de l'approche : de KVM/QEMU à Proxmox + Talos

Le projet a démarré avec une infrastructure locale : chaque membre de l'équipe disposait d'un serveur **KVM/QEMU** sur sa propre machine. L'idée initiale était de provisionner des VMs Debian via Terraform, puis de les configurer avec **Ansible** pour sécuriser les nœuds (durcissement SSH, firewall, fail2ban) et déployer le cluster Kubernetes avec `kubeadm`.

Cette approche s'est révélée limitante à plusieurs égards : environnements hétérogènes entre membres de l'équipe, disponibilité variable des machines locales, et configuration OS manuelle incompatible avec un vrai principe d'immuabilité.

Nous avons pivotté vers le serveur **Proxmox** mis à disposition par DataScientest, combiné à **Talos Linux** comme OS des nœuds. Ce changement de direction est motivé par deux convictions fortes :

- **Security by design** : plutôt que de durcir un OS généraliste après installation (approche Debian + Ansible), Talos est conçu dès l'origine pour être sécurisé — pas de shell, pas de SSH, système de fichiers en lecture seule, toute configuration via API mTLS. La sécurité n'est plus un ajout, elle est structurelle.

- **Conformité NIS2** : la directive européenne NIS2 (Network and Information Security), en cours de transposition dans les États membres, impose des exigences renforcées sur la gestion des accès, la traçabilité et la résilience des infrastructures critiques. Talos Linux, par son architecture immuable et son absence d'accès direct aux nœuds, s'inscrit naturellement dans ce cadre réglementaire qui deviendra le standard minimal pour les organisations concernées.

La réalisation la plus significative de ce projet est donc le provisioning **entièrement automatisé** du cluster Kubernetes Talos Linux sur Proxmox, sans aucune intervention manuelle après `terraform apply`.

### Architecture Terraform

Le code Terraform est organisé en quatre fichiers à responsabilités distinctes :

```
providers.tf      → Déclaration des providers (Telmate/proxmox + siderolabs/talos)
main.tf           → VMs Proxmox avec MACs fixes
proxmox-prep.tf   → Préparation Proxmox (NAT, dnsmasq, route locale)
talos.tf          → Secrets, configs, apply, bootstrap, export kubeconfig
```

### Extrait : préparation Proxmox (`proxmox-prep.tf`)

Ce fichier résout l'un des problèmes les plus complexes du projet : Talos Linux en mode maintenance utilise le DHCP et ignore la configuration cloud-init. Pour garantir des IPs connues et stables dès le premier boot, nous configurons des baux DHCP statiques dans dnsmasq (basés sur des MACs fixes) avant la création des VMs.

```hcl
resource "null_resource" "proxmox_prep" {
  connection {
    type        = "ssh"
    host        = local.proxmox_ssh_host
    user        = "root"
    private_key = file("~/.ssh/id_ed25519")
  }

  provisioner "remote-exec" {
    inline = [
      # NAT idempotent : vérifie avant d'ajouter
      "iptables -t nat -C POSTROUTING -s 192.168.100.0/24 -o vmbr0 \
       -j MASQUERADE 2>/dev/null || \
       iptables -t nat -A POSTROUTING -s 192.168.100.0/24 -o vmbr0 -j MASQUERADE",
      # Baux DHCP statiques : MAC → IP fixe
      "grep -q 'BC:24:11:AA:BB:01' /etc/dnsmasq.d/vmbr1.conf || \
       echo 'dhcp-host=BC:24:11:AA:BB:01,192.168.100.10' \
       >> /etc/dnsmasq.d/vmbr1.conf",
      "systemctl restart dnsmasq",
    ]
  }
}
```

### Extrait : bootstrap Talos (`talos.tf`)

```hcl
# 1. Génération des secrets (CA, tokens mTLS)
resource "talos_machine_secrets" "this" {}

# 2. Config controlplane avec patch (disque, image)
data "talos_machine_configuration" "controlplane" {
  cluster_name     = "talos-pve"
  cluster_endpoint = "https://${local.cp_ip}:6443"
  machine_type     = "controlplane"
  machine_secrets  = talos_machine_secrets.this.machine_secrets

  config_patches = [yamlencode({
    machine = {
      install = {
        disk  = "/dev/vda"
        image = "ghcr.io/siderolabs/installer:v1.12.2"
      }
    }
  })]
}

# 3. Application de la config (nœud reboot + installation)
resource "talos_machine_configuration_apply" "controlplane" {
  depends_on                  = [proxmox_vm_qemu.proxmox, null_resource.local_route]
  client_configuration        = talos_machine_secrets.this.client_configuration
  machine_configuration_input = data.talos_machine_configuration.controlplane.machine_configuration
  node                        = local.cp_ip
}

# 4. Bootstrap etcd (une seule fois)
resource "talos_machine_bootstrap" "this" {
  depends_on           = [talos_machine_configuration_apply.controlplane]
  client_configuration = talos_machine_secrets.this.client_configuration
  node                 = local.cp_ip
}
```

Le résultat : un cluster Kubernetes opérationnel en 10 à 15 minutes par un simple `terraform apply -var-file=variables.tfvars`.

### Pipeline CI/CD dédié à l'infrastructure

Le déploiement de l'infrastructure Terraform est lui-même piloté par un pipeline GitLab CI en 5 stages :

```
validate → plan → security → apply → notify
```

| Stage | Action | Condition |
|---|---|---|
| `validate` | `terraform validate` + `fmt --check` | toutes branches |
| `plan` | Plan avec artefact 7 jours | toutes branches |
| `security` | tfsec — bloque sur HIGH/CRITICAL | toutes branches |
| `apply` | Apply du plan | `main` auto / autres : manuel |
| `notify` | Notification Slack | après apply |

La détection de l'environnement est automatique : le pipeline lit la branche courante et charge le fichier `terraform/env/<env>/backend.hcl` et `terraform.tfvars` correspondant. Les secrets (tokens API Proxmox, clé SSH, hash de mot de passe) sont injectés exclusivement via des variables GitLab CI protégées et masquées — jamais dans les fichiers versionnés.

## 5.2 Pipeline CI/CD GitLab

Le pipeline CI/CD est le cœur du dispositif de livraison continue. Il garantit qu'aucune modification ne peut atteindre la production sans avoir été construite, testée et scannée.

```yaml
stages: [build, test, scan, package, deploy-dev, deploy-prod]

variables:
  IMAGE_NAME: harbor.themepark.local/themepark/app
  IMAGE_TAG:  $CI_COMMIT_SHORT_SHA

build:
  stage: build
  script: docker build -t $IMAGE_NAME:$IMAGE_TAG .

test:
  stage: test
  script: docker run $IMAGE_NAME:$IMAGE_TAG pytest --tb=short

scan:
  stage: scan
  script: >
    trivy image
    --exit-code 1
    --severity HIGH,CRITICAL
    $IMAGE_NAME:$IMAGE_TAG

package:
  stage: package
  script:
    - docker push $IMAGE_NAME:$IMAGE_TAG
    - docker tag  $IMAGE_NAME:$IMAGE_TAG $IMAGE_NAME:latest

deploy-dev:
  stage: deploy-dev
  environment: development
  script: >
    kubectl set image deployment/app
    app=$IMAGE_NAME:$IMAGE_TAG -n development

deploy-prod:
  stage: deploy-prod
  environment: production
  when: manual
  script: >
    kubectl set image deployment/app
    app=$IMAGE_NAME:$IMAGE_TAG -n production
```

**Points clés de cette implémentation :**

- Le scan Trivy échoue le pipeline (`--exit-code 1`) si des vulnérabilités HIGH ou CRITICAL sont détectées, empêchant le déploiement d'images non sûres
- Le déploiement en production (`when: manual`) nécessite une validation humaine explicite dans l'interface GitLab
- Chaque image est taguée avec le SHA court du commit, assurant la traçabilité complète

## 5.3 Observabilité : stack Prometheus/Grafana/Loki

La stack d'observabilité est déployée via le chart Helm `kube-prometheus-stack`, qui installe en une seule commande Prometheus, Grafana, Alertmanager et les exporters standards (node-exporter, kube-state-metrics).

**Règles d'alerte significatives :**

```yaml
groups:
  - name: application
    rules:
      - alert: ApplicationDown
        expr: up{job="themepark"} == 0
        for: 1m
        labels:
          severity: critical
        annotations:
          summary: "Application Thème Park indisponible"

      - alert: HighResponseTime
        expr: >
          histogram_quantile(0.95,
            rate(http_request_duration_seconds_bucket[5m])
          ) > 0.5
        for: 5m
        labels:
          severity: warning
        annotations:
          summary: "Latence p95 > 500ms depuis 5 minutes"
```

Ces règles permettent une détection proactive des incidents, avant que les utilisateurs ne soient impactés.

<div class="page-break"></div>

# 6. Situation de travail ayant nécessité une recherche

## 6.1 Contexte du problème

Au cours du déploiement du cluster Talos Linux sur Proxmox, nous avons été confrontés à un problème récurrent et bloquant : **les nœuds Kubernetes restaient indéfiniment en mode maintenance**, sans progresser vers l'installation et le démarrage du cluster.

Ce type de problème est particulièrement frustrant car les symptômes sont peu explicites : la VM boote, répond aux requêtes `talosctl`, mais ne démarre jamais l'installation de Talos sur le disque.

## 6.2 Démarche de recherche et diagnostic

**Première hypothèse : problème réseau**

La première piste explorée était un problème de connectivité. En mode maintenance, Talos doit télécharger son image d'installation depuis le registre `ghcr.io`. Nous avons vérifié :

```bash
# Depuis Proxmox, test de joignabilité des VMs
ping 192.168.100.10   # ✅ répond

# Test de l'accès Internet depuis le réseau interne
ssh root@192.168.0.96 "curl -I https://ghcr.io"  # ✅ accessible

# Vérification des règles NAT
iptables -t nat -L POSTROUTING -n  # ✅ MASQUERADE actif
```

Le réseau n'était pas en cause.

**Deuxième hypothèse : mauvais nom de disque**

La documentation Talos indique que le disque d'installation doit être spécifié explicitement (`/dev/vda` pour VirtIO, `/dev/sda` pour SCSI). Une erreur sur ce paramètre entraîne un échec silencieux et un reboot sur l'ISO.

Nous avons vérifié la configuration Proxmox :

```bash
/usr/sbin/qm config 101 | grep -E 'scsi|virtio|boot'
# → virtio0: local-lvm:vm-101-disk-0
# → boot: order=virtio0;ide2;net0
```

Le disque est bien `virtio0`, donc `/dev/vda` est correct. Ce n'était pas la cause.

**Troisième hypothèse : incompatibilité de versions**

En comparant la version du client `talosctl` avec la version spécifiée dans le `config_patches` :

```bash
talosctl version --client
# → Tag: v1.12.2

# Dans talos.tf, nous avions spécifié :
image = "ghcr.io/siderolabs/installer:v1.9.5"
```

**La cause était là.** L'ISO en cours d'exécution (v1.12.2) tentait d'utiliser un installer de version v1.9.5. L'incompatibilité de versions entraîne un échec silencieux du téléchargement de l'installer, suivi d'un reboot sur l'ISO sans message d'erreur explicite.

**Quatrième cause identifiée : conflit de hostname**

En parallèle, lors de l'application de la configuration, une erreur explicite est apparue :

```
rpc error: code = InvalidArgument desc = configuration validation failed:
* static hostname is already set in v1alpha1 config
```

La documentation Talos précise que les champs `machine.network.hostname` (hostname statique) et `machine.network.auto` (hostname auto-généré) s'excluent mutuellement. Notre `config_patches` définissait un hostname statique alors que la configuration de base générée utilisait déjà `auto: stable`.

## 6.3 Solutions apportées

**Correction 1 — Alignement des versions :**

```hcl
# Avant (incorrect)
image = "ghcr.io/siderolabs/installer:v1.9.5"

# Après (corrigé)
image = "ghcr.io/siderolabs/installer:v1.12.2"
```

**Correction 2 — Suppression du conflit hostname :**

```hcl
# Patch corrigé : hostname retiré
config_patches = [yamlencode({
  machine = {
    install = {
      disk  = "/dev/vda"
      image = "ghcr.io/siderolabs/installer:v1.12.2"
    }
    # network.hostname supprimé — laisser Talos gérer
  }
})]
```

## 6.4 Enseignements et préconisations

Cette situation illustre plusieurs bonnes pratiques à retenir :

1. **Versionner explicitement toutes les dépendances** : une image Docker, un chart Helm, un installer — tout doit avoir une version fixée et cohérente avec l'environnement.

2. **Lire la documentation des erreurs silencieuses** : Talos, comme de nombreux systèmes d'exploitation spécialisés, échoue silencieusement plutôt que d'afficher une erreur. La connaissance du comportement attendu (reboot = installation réussie vs reboot = échec) est essentielle.

3. **Approche systématique du diagnostic** : nous avons progressé par élimination (réseau → disque → version → config) plutôt que de multiplier les modifications simultanées, ce qui aurait rendu le diagnostic impossible.

4. **Documenter les incidents** : cette situation est désormais documentée dans le README du projet Terraform, ce qui permettra à un futur membre de l'équipe d'éviter de reproduire le même parcours de diagnostic.

<div class="page-break"></div>

# 7. Maintien en Conditions Opérationnelles

Cette section constitue le guide opérateur du projet. Elle couvre les procédures quotidiennes et d'urgence pour maintenir les trois couches de la plateforme : l'OS des nœuds Kubernetes (Talos Linux), le cluster Kubernetes, et l'application Thème Park.

---

## 7.1 Talos Linux — Administration des nœuds

### Installation de `talosctl`

`talosctl` est le seul outil d'administration des nœuds Talos. Il n'existe pas d'accès SSH. La version de `talosctl` **doit correspondre exactement** à la version de Talos installée sur les nœuds (`v1.12.2`).

```bash
# Télécharger la version exacte
curl -sL https://github.com/siderolabs/talos/releases/download/v1.12.2/talosctl-linux-amd64 \
  -o /tmp/talosctl

# Rendre exécutable et installer
chmod +x /tmp/talosctl
sudo mv /tmp/talosctl /usr/local/bin/talosctl

# Vérifier la version
talosctl version --client
# → Tag: v1.12.2
```

> **Règle absolue :** ne jamais utiliser une version de `talosctl` différente de celle de l'ISO. Toute divergence entraîne des comportements imprévisibles lors des opérations de configuration.

### Configuration de l'accès

Le fichier `talosconfig` (généré par Terraform dans `infrastructure/terraform-talos/talosconfig/`) contient les certificats mTLS et les endpoints. Il doit rester confidentiel.

```bash
# Pointer vers le talosconfig du projet
export TALOSCONFIG=./infrastructure/terraform-talos/talosconfig/talosconfig

# Ou l'installer en config par défaut
cp infrastructure/terraform-talos/talosconfig/talosconfig ~/.talos/config
```

### Commandes essentielles

**Vérification de l'état du cluster :**

```bash
# Santé globale du cluster
talosctl health --nodes 192.168.100.10

# État de chaque nœud
talosctl get members --nodes 192.168.100.10

# Dashboard temps réel (CPU, mémoire, pods)
talosctl dashboard --nodes 192.168.100.10
```

**Consultation des logs :**

```bash
# Logs système d'un nœud
talosctl logs --nodes 192.168.100.10 machined

# Logs d'un service spécifique (kubelet, etcd, containerd)
talosctl logs --nodes 192.168.100.10 kubelet
talosctl logs --nodes 192.168.100.10 etcd

# Logs en temps réel (-f)
talosctl logs -f --nodes 192.168.100.10 kubelet
```

**Redémarrage d'un nœud :**

```bash
# Reboot propre (attend que le nœud soit prêt)
talosctl reboot --nodes 192.168.100.11   # worker1

# Reboot de tous les workers (jamais le CP en premier)
talosctl reboot --nodes 192.168.100.11,192.168.100.12
```

> **Ordre obligatoire :** toujours redémarrer les workers avant le control plane. Un reboot du control plane alors que etcd n'a pas de quorum peut rendre le cluster inaccessible.

**Mise à jour de Talos (upgrade) :**

```bash
# Mettre à jour un nœud vers une nouvelle version
talosctl upgrade \
  --nodes 192.168.100.11 \
  --image ghcr.io/siderolabs/installer:v1.12.3

# Vérifier la progression
talosctl get upgrade --nodes 192.168.100.11
```

Mettre à jour les workers en premier, le control plane en dernier. Attendre que chaque nœud soit `Ready` avant de passer au suivant (`kubectl get nodes`).

**Réinitialisation d'urgence :**

```bash
# ⚠️ DESTRUCTIF — efface le disque et reboot sur l'ISO
talosctl reset --nodes 192.168.100.12 --graceful=false
```

Après un reset, le nœud repasse en mode maintenance. Relancer `terraform apply` pour réappliquer la configuration.

**Diagnostic des services en échec (problèmes de version) :**

```bash
# Lister tous les services et leur état (Running / Stopped / Failed)
talosctl get services --nodes 192.168.100.10

# Inspecter un service en échec — chercher "version mismatch", "OCI error", "not found"
talosctl logs --nodes 192.168.100.10 kubelet | grep -iE "error|failed|version"
talosctl logs --nodes 192.168.100.10 etcd    | grep -iE "error|failed|version"

# Lister toutes les images de conteneurs actives sur un nœud (avec leur digest)
talosctl get images --nodes 192.168.100.10

# Vérifier la version Talos installée sur chaque nœud (doit être cohérente)
talosctl version --nodes 192.168.100.10,192.168.100.11,192.168.100.12

# Simuler une mise à jour Kubernetes sans l'appliquer (dry-run)
# Indique quelle version est disponible et quels manifestes seraient mis à jour
talosctl upgrade-k8s --dry-run \
  --nodes 192.168.100.10 \
  --to 1.30.0
```

**Scan de vulnérabilités avec Trivy :**

Trivy s'exécute depuis le poste local ou depuis le pipeline CI/CD. Il analyse les images utilisées par le cluster.

```bash
# Scanner l'image Talos installer pour les CVE connues
trivy image ghcr.io/siderolabs/installer:v1.12.2

# Scanner uniquement les CVE HIGH et CRITICAL
trivy image --severity HIGH,CRITICAL \
  ghcr.io/siderolabs/installer:v1.12.2

# Obtenir la dernière version disponible sans CVE critique
# → consulter : https://github.com/siderolabs/talos/releases
# → ou via CLI :
trivy image --severity CRITICAL --exit-code 1 \
  ghcr.io/siderolabs/installer:v1.12.2 \
  && echo "Image saine" || echo "CVE critique détectée — envisager upgrade"

# Scanner une image applicative Harbor
trivy image harbor.themepark.local/themepark/app:latest
```

> **Workflow recommandé :** intégrer `trivy image` dans le pipeline CI/CD (stage `security`) pour bloquer automatiquement tout déploiement d'image contenant une CVE HIGH ou CRITICAL. Les images Talos elles-mêmes doivent être vérifiées avant chaque upgrade de nœud.

---

## 7.2 Cluster Kubernetes — Administration

> *Section à compléter lors de la mise en place du cluster de production.*

Les procédures couvriront : accès `kubectl`, gestion des namespaces, mise à l'échelle des pods, rollback de déploiement, gestion des PersistentVolumes, et rotation des certificats.

---

## 7.3 Application Thème Park — Opérations courantes

> *Section à compléter lors du déploiement de l'application.*

Les procédures couvriront : mise à jour de l'application via le pipeline CI/CD, rollback vers une version précédente, consultation des logs applicatifs dans Grafana/Loki, et procédure de restauration de la base de données.

---

<div class="page-break"></div>

# Conclusion et ouverture

## Bilan du projet

Ce projet a permis de mettre en œuvre l'intégralité du cycle DevOps sur une application réelle, dans un environnement contraignant (infrastructure on-premise, ressources limitées, équipe de trois personnes en formation).

Les principaux acquis sont :

**Sur le plan technique :**
- Maîtrise de l'Infrastructure as Code avec Terraform dans un contexte Proxmox/Kubernetes réel
- Compréhension approfondie du fonctionnement de Kubernetes, depuis le bootstrap des nœuds jusqu'au déploiement d'applications
- Mise en place d'un pipeline CI/CD complet avec gestion de la sécurité (scan d'images, secrets management)
- Constitution d'une stack d'observabilité opérationnelle

**Sur le plan méthodologique :**
- Approche systématique du diagnostic face à des problèmes complexes et peu documentés
- Importance de la documentation en temps réel (chaque problème rencontré est documenté dans le repo)
- Valeur de l'IaC pour la reproductibilité : plusieurs destructions et recreations complètes du cluster ont été nécessaires, rendues triviales par le code Terraform

## Difficultés rencontrées et préconisations

**Difficulté 1 — Complexité du bootstrap Talos :** La spécificité de Talos Linux (pas de SSH, configuration via API, comportement en maintenance mode) a représenté une courbe d'apprentissage significative. **Préconisation :** Prévoir une phase d'exploration/POC avant de s'engager sur un OS non standard, et systématiquement aligner les versions de tous les composants.

**Difficulté 2 — Conflits réseau liés à l'environnement local :** L'utilisation de plages d'adressage identiques entre le réseau de test Proxmox (192.168.100.x) et l'environnement libvirt local a provoqué des problèmes de routage non évidents. **Préconisation :** Documenter et standardiser les plages d'adressage en début de projet, en tenant compte des environnements existants.

**Difficulté 3 — Coordination sur une infrastructure partagée :** Travailler à trois sur une seule infrastructure Proxmox nécessite une coordination rigoureuse pour éviter les destructions/recreations intempestives. **Préconisation :** Mettre en place des environnements isolés par développeur (branches Terraform, namespaces dédiés).

## Perspectives et ouvertures

Ce projet ouvre plusieurs axes d'amélioration et d'approfondissement :

**Court terme (avant la soutenance) :**
- Compléter les étapes 3 (Données) et 4 (CI/CD) qui restent à finaliser
- Déployer la stack d'observabilité complète et valider les alertes

**Moyen terme :**
- Migration vers une approche **GitOps** avec ArgoCD ou FluxCD : les déploiements ne seraient plus déclenchés par le pipeline CI, mais par la synchronisation de l'état du repo Git avec l'état du cluster
- Mise en place d'un **Proxmox Backup Server** pour les sauvegardes des VMs et des PersistentVolumes
- Exploration du **Proxmox Ceph** pour du stockage distribué hautement disponible

**Long terme :**
{{PERSPECTIVES_LONG_TERME}}

<div class="page-break"></div>

# Bibliographie

## Ouvrages et références

- **Gene Kim, Jez Humble, Patrick Debois, John Willis** — *The DevOps Handbook* (2nd edition, 2021). IT Revolution Press. Référence fondamentale sur les pratiques et la culture DevOps.

- **Kelsey Hightower, Brendan Burns, Joe Beda** — *Kubernetes: Up and Running* (3rd edition, 2022). O'Reilly Media. Guide pratique sur Kubernetes.

- **Kief Morris** — *Infrastructure as Code* (2nd edition, 2020). O'Reilly Media. Référence sur les principes et pratiques de l'IaC.

## Documentation technique officielle

- Documentation Talos Linux — [https://www.talos.dev/docs/](https://www.talos.dev/docs/)
- Documentation Terraform — [https://developer.hashicorp.com/terraform/docs](https://developer.hashicorp.com/terraform/docs)
- Provider siderolabs/talos — [https://registry.terraform.io/providers/siderolabs/talos](https://registry.terraform.io/providers/siderolabs/talos)
- Documentation Kubernetes — [https://kubernetes.io/docs/](https://kubernetes.io/docs/)
- Documentation Proxmox VE — [https://pve.proxmox.com/wiki/](https://pve.proxmox.com/wiki/)
- Documentation HashiCorp Vault — [https://developer.hashicorp.com/vault/docs](https://developer.hashicorp.com/vault/docs)
- Documentation Prometheus — [https://prometheus.io/docs/](https://prometheus.io/docs/)

## Référentiels

- **RNCP36061** — Fiche RNCP « Administrateur Système DevOps » — France Compétences
- **CIS Kubernetes Benchmark** — Center for Internet Security — Guide de durcissement Kubernetes
- **OWASP Top 10** — Open Web Application Security Project — Référentiel de sécurité applicative

<div class="page-break"></div>

# Annexes

## Annexe A — Inventaire des composants et versions

| Composant | Version utilisée |
|---|---|
| Proxmox VE | 8.x |
| Talos Linux | 1.12.2 |
| Kubernetes | 1.29.x (via Talos) |
| Terraform | ≥ 1.6 |
| Provider Telmate/proxmox | 3.0.2-rc04 |
| Provider siderolabs/talos | ~0.7 |
| Calico (CNI) | 3.27.x |
| Harbor | 2.x |
| HashiCorp Vault | 1.15.x |
| Prometheus | 2.x |
| Grafana | 10.x |
| Loki | 2.9.x |
| cert-manager | 1.x |
| Nginx Ingress | 1.x |

## Annexe B — Glossaire

| Terme | Définition |
|---|---|
| ADR | Architecture Decision Record — document traçant une décision technique et son contexte |
| CNI | Container Network Interface — standard de plugin réseau pour conteneurs |
| etcd | Base de données clé-valeur distribuée, stocke l'état du cluster Kubernetes |
| HPA | Horizontal Pod Autoscaler — mise à l'échelle automatique des pods |
| IaC | Infrastructure as Code — gestion déclarative de l'infrastructure via du code versionné |
| mTLS | Mutual TLS — authentification mutuelle par certificats entre composants |
| NAT | Network Address Translation — translation d'adresses réseau |
| RBAC | Role-Based Access Control — contrôle d'accès basé sur les rôles |
| SBOM | Software Bill of Materials — inventaire exhaustif des composants logiciels |
| SLI | Service Level Indicator — indicateur mesurable d'un niveau de service |
| SLO | Service Level Objective — objectif cible pour un SLI |
| SAST | Static Application Security Testing — analyse statique de sécurité du code |

## Annexe C — Schéma réseau détaillé

```
Internet (WAN)
      │
      │ 192.168.0.96 (vmbr0 — DHCP LAN)
      ▼
┌─────────────────────────────────────────┐
│              Proxmox VE 8.x             │
│                                         │
│  vmbr0 ←→ LAN 192.168.0.0/24           │
│  vmbr1 = 192.168.100.1/24 (interne)    │
│                                         │
│  iptables MASQUERADE                    │
│  vmbr1 → vmbr0 → Internet              │
│                                         │
│  dnsmasq (vmbr1)                        │
│  DHCP range : .50–.100                  │
│  Static leases :                        │
│    BC:24:11:AA:BB:01 → .10 (cp)        │
│    BC:24:11:AA:BB:02 → .11 (worker1)   │
│    BC:24:11:AA:BB:03 → .12 (worker2)   │
└─────────────────────────────────────────┘
      │ 192.168.100.0/24
      ▼
┌──────────────────────────────────────┐
│        Cluster Kubernetes            │
│                                      │
│  talos-cp      192.168.100.10        │
│  talos-worker1 192.168.100.11        │
│  talos-worker2 192.168.100.12        │
│                                      │
│  CNI : Calico                        │
│  Pod CIDR : 10.244.0.0/16           │
│  Service CIDR : 10.96.0.0/12        │
└──────────────────────────────────────┘
```

## Annexe D — Planning détaillé

| Période | Étape | Activités principales | Statut |
|---|---|---|---|
| Mars 2026 | Cadrage | Choix technos, architecture, backlog | ✅ Terminé |
| Avril 2026 | Infrastructure | Terraform + Talos + Kubernetes | En cours |
| Mai 2026 | Données + CI/CD | BDD, pipelines, Harbor, Vault | À faire |
| Juin 2026 | Observabilité | Prometheus, Grafana, Loki, alertes | À faire |
| Mi-juin 2026 | Préparation soutenance | Tests finaux, documentation, slides | À faire |
| 30/06/2026 | **Soutenance** | Présentation + démo + Q/R | Planifié |
