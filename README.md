# Projet DevOps "Déploiement et cycle de vie d'une application"
## Online Boutique (microservice-devops-project)


{{DEVOPS_NAME}} - {{SCHOOL_NAME}} - {{TEAM}}
Session : {{SESSION}}
{{CONTACT_EMAIL}}

# Contexte et objectifs

- Formation: RNCP36061 « Administrateur Système DevOps »
- Organisation de l’évaluation: présentiel à Paris. Remises attendues: Dossier Professionnel (DP), projet fil rouge, rapport écrit, entretien technique, QCM, entretien final
- Documents de référence:
    - [RNCP – Détails de validation](https://docs.google.com/document/d/1R9l3U-EpyFmI5Dx9f0NkKSr065mEFA1c/edit?usp=share_link&ouid=101289792124210529508&rtpof=true&sd=true)
    - [Guide – Dossier Projet](https://docs.google.com/presentation/d/1-XcjCfzGO1DF1sFut0lYUZrI_6VHlevm/edit?usp=share_link&ouid=101289792124210529508&rtpof=true&sd=true)

# Périmètre

-  Application: Online Boutique (microservice-devops-project), application e-commerce en architecture microservices composée de 11 services polyglottes (Go, Java, Python, Node.js, .NET) — fork Datascientest du projet officiel Google Cloud Platform
- Objectif: industrialiser le déploiement et le cycle de vie de l'application via les pratiques DevOps (IaC, CI/CD, observabilité, sécurisation)
- Équipe: Projet en groupe, dépôt Git dédié

# Livrables globaux

- Schéma d’implémentation DevOps (architecture et flux)
![schéma de l'infrastructure](/Infrastructure.png "schéma de l'infrastructure")

- Scripts d’infrastructure et de déploiement
- Déploiement opérationnel de l’application sur l’architecture choisie
- Artefacts data: schémas, scripts de création BDD ou stockage, fichiers de requêtes
- Pipelines CI/CD pour build, tests, déploiement et livraison
- Monitoring: métriques, dashboard, alerting et actions automatiques
- Documentation GitHub complète + procédure d’installation + Gitlab
- Support de soutenance: PowerPoint + Démo ou GitHub complet

# Contraintes et exigences

- Sécurité: durcissement des composants et des réseaux, secrets management, moindre privilège
- Disponibilité: haute disponibilité, sauvegardes et restauration testées
- Traçabilité: logs centralisés, audit, versionnage Git
- Automatisation: IaC privilégiée, CI/CD, tests automatisés
- Cloud recommandé pour l’hébergement et les services managés (bonus)

---

# Étapes et livrables par phase

## Étape 0 — Cadrage

- [x]  Atelier de cadrage: contexte, acteurs, objectifs, KPIs
- [x]  Cartographie de l’existant: appli, dépendances, environnements, flux réseau, données
- [x]  Définition des exigences fonctionnelles et non-fonctionnelles (SLA, sécurité, coûts)
- [x]  Choix des outils cibles (Git provider, CI, Kubernetes, cloud, monitoring)

Livrables:

- [ ]  Backlog initial et jalons

## Étape 1 — Cahier des charges et prise en main

- [ ]  Créer le dépôt Git de l’équipe projet et importer l’application existante
- [ ]  Standardiser l’arborescence, README, convention de branches et commits
- [ ]  Définir le schéma d’implémentation DevOps (build, test, déploiement, observabilité)

Livrables:

- [ ]  Cahier des charges détaillé (ce document)
- [ ]  Schéma d’implémentation DevOps
- [ ]  Dépôt Git organisé et documenté

## Étape 2 — Infrastructure: configurer, déployer, sécuriser

- [ ]  Concevoir l’architecture (Kubernetes, VMs, ou mix) et le réseau (VPC, subnets, ingress)

# Déploiement

Pour effectuer notre déploiement, nous utilisons Proxmox comme hyperviseur de destination, et Terraform pour le déploiement.

Pour fonctionner, il faut réaliser quelques étapes initiales dans proxmox afin de paramétrer le réseau et créer notre cluster Kubernetes :

## Création d'une interface vmbr1 dans proxmox
sur le noeud, aller dans "Système > Réseau" puis faire "Créer > Linux Bridge > Nom: vmbr1 > IPv4: 192.168.100.1/24" puis "Créer"

## Activation du forwarding ip et IP masquerade
```console
echo “net.ipv4.ip_forward=1” >> /etc/sysctl.conf
sysctl -p
sysctl net.ipv4.ip_forward

iptables -t nat -A POSTROUTING -s 192.168.100.0/24 -o vmbr0 -j MASQUERADE
iptables -A FORWARD -i vmbr1 -o vmbr0 -j ACCEPT
iptables -A FORWARD -i vmbr0 -o vmbr1 -m state --state RELATED,ESTABLISHED -j ACCEPT
```

## Installation de la persistence iptables et de dnsmasq (dhcp)
```console
apt update
apt install -y iptables-persistent
apt install -y dnsmasq
```

nano /etc/dnsmasq.d/vmbr1.conf

```text
interface=vmbr1
bind-interfaces
dhcp-range=192.168.100.50,192.168.100.100,12h
dhcp-option=3,192.168.100.1
dhcp-option=6,1.1.1.1,8.8.8.8
port=0
```
```console
systemctl restart dnsmasq.service
systemctl enable dnsmasq.service
```

## Créer l'utilisateur sur proxmox (au niveau du datacenter, pas du node)
Aller dans "Datacenter > Permissions > Utilisateurs > Ajouter > Nom: donner un nom"
3 Aller dans "Datacenter > Permissions > Ajouter > Permission de l'utilisateur > Chemin d'acces: / Uti:isateur: nom donné précédement, Role: Administrator"

## Création de l'utilisateur sur le bastion (noeud pve)
```console
adduser cyril
usermod -aG sudo cyril
```

# Déploiement de l'infrastructure via Terraform et Gitlab CICD

# Accès aux VM depuis l'extérieur

Pour se connecter à nos VM depuis chez nous, il faut réaliser un transfert de port avec SSH pour établir la connection aux VM en passant par le bastion.

Etablissement du tunnel :
```console
ssh -L 2222:192.168.100.11:22  cyril@62.210.88.147
```

Utilisation du tunnel :
```console
ssh localhost -p 2222
```

# Installation de l’infra de base :

Hyperviseur :

Initialement, notre projet visait a déployer notre cluster sur une machine physique (onpremmise), pour des acpects de collaboration, de sécurisation et de protection de la vie personnelle, une nouvelle approcha a été mise en place.

L’hyperviseur devait être constitué d’une machine Linux, utiliserant Terraform pour créer 3 machines virutelles permettant de faire tourner un cluster Kubernetes en local. La solution d’Hyperviseur retenue etait KVM car elle est au niveau du noyaux Linux et constitue donc un hyperviseur de couche 1. Le management web est réalisé via Cockpit. Ce serveur devait configuré via 3 rôles ansible qui ont pour fonction de paramétrer :

- Le réseau (IP, routage, forwarding ip)
- La sécurité (anti brute-force ssh et http via fail2ban, confiugration ssh acces par clef et root interdit, firewall)
- Utilisateurs (création d’un compte utilisateur pour ne pas travailler depuis l’utilisateur root)

Le choix finalement s'est porté sur un serveur Proxmox mis a disposition par Datascientest et accessible par Internet.
Un compte spécial pour Terraform a été créé sur le serveur, et le code IaC a été publié sur un gitlab privé pour automatiser la mise en place de 3 VM Talos Linux.

Cluster Kubernetes :

Déploiement via Terraform de 3 VM linux debian 12 pour l’hyperviseur KVM (configuration : 2 CPU, 4Go de RAM, 20Go HDD)

Configuration de chaque noeud (1 master + 2 slaves) via 3 rôles ansible

Rôle noeud Kubernetes (s’applique au maitre et aux slaves) :

Sécurisation

Configuration du routage réseau

Rôle Noeud master :

Configuration du noeud comme master

Rôle Noeud slave :

Configuration du noeud comme slave

*<< ce qui suit est dans la partie développement de la solution et non dans la partie infrastructure d’hypervision >>*

Création de 3 namespace :

1. team : gitlab, repo docker, sauvegarde, vault pour la gestion des secrets
2. développement : environnement de développement contenant service applicatif et bdd, monitoring, log, sauvegarde (proxmox backup server + minio ?).
3. production : environnement de production contenant service applicatif et bdd, monitoring, log, sauvegarde (proxmox backup server + minio ?).

Bonus : synchronisation et chiffrement des sauvegardes stockées par minio vers dépot distant AWS S3

- [ ]  Mettre en place l’IaC (Terraform/Ansible) et les scripts d’installation
- [ ]  Sécuriser: réseau, images, secrets, IAM, pare-feu, TLS, politiques Pod/NS
- [ ]  Haute disponibilité: multi-zones, HPA, redondance, backups et plan de restauration
- [ ]  Bonus: utiliser des services cloud managés (DBaaS, Object Storage, Registry)

Livrables:

- [ ]  Diagrammes d’architecture (logique, physique, réseau)
- [ ]  Code IaC et scripts d’installation
- [ ]  Procédure de déploiement reproductible

## Étape 3 — Données: ingestion et consommation

- [ ]  Choisir le stockage: relationnel, NoSQL, file system, bloc ou objet selon besoins
- [ ]  Définir l’architecture des données et relations entre entités
- [ ]  Écrire les scripts d’initialisation et les requêtes de test

Livrables:

- [ ]  Diagrammes UML et schéma de données
- [ ]  Scripts de création BDD ou buckets, et fichiers de requêtes

## Étape 4 — Pipelines CI/CD

- [ ]  Mettre en place pipelines pour build, tests, scans, packaging et déploiement
- [ ]  Créer 2 environnements distincts: développement et production
- [ ]  Tests automatisés avant tout déploiement prod
- [ ]  Gestion des secrets, artefacts et promotions entre environnements

Livrables:

- [ ]  Fichiers de pipeline (ex: GitHub Actions, GitLab CI, Jenkinsfiles)
- [ ]  Stratégie de versioning, tagging et release notes

## Étape 5 — Observabilité et SRE (bonus)

- [ ]  Définir métriques et SLO/SLI, health checks

- [ ]  Créer un dashboard de supervision
- [ ]  Définir des seuils, alertes et actions automatiques

Livrables:

- [ ]  Dashboards, règles d’alerting et runbooks

## Étape 6 — Démo et soutenance (semaine du 30/06/2026)

- [ ]  Démo: application stable et sans bugs bloquants
- [ ]  Documentation GitHub: installation, run local/prod, troubleshooting
- [ ]  Présentation 20 min + 10 min Q/R

Livrables:

- [ ]  Support de présentation ou repo GitHub autoportant
- [ ]  Rapport écrit technique + Dossier Professionnel

---

# Organisation de projet

- Gouvernance: points hebdo, canaux de communication, décisions documentées
- Qualité: revues de code, linting, tests, définition de done
- Sécurité: revue de dépendances, SBOM, scanners SAST/DAST, politique secrets
- Gestion des risques: registre des risques, plans de mitigation et contingence
- Planning et jalons:
    - Cadrage et Cahier des charges: Septembre
    - Infra et Données: Octobre–Novembre
    - CI/CD et Observabilité: Novembre
    - Préparation soutenance: fin Novembre–début Décembre

# Annexes

- Glossaire et acronymes
- Inventaire des composants et versions
- Checklists d’acceptation par étape
- Liens utiles: dépôt Git, board agile, registry, dashboards