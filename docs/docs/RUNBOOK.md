# RUNBOOK — Guide d'exploitation
## Projet "Online Boutique" — Déploiement et cycle de vie d'une application

**Auteur :** Glody (BEKINDO AMBA)
**Projet :** RNCP36061 — Administrateur Système DevOps
**Dernière mise à jour :24 juin 2026

---

## Table des matières

1. [Informations générales](#1-informations-générales)
2. [Procédures d'accès](#2-procédures-daccès)
3. [Procédures de déploiement](#3-procédures-de-déploiement)
4. [Procédures de vérification (santé du système)](#4-procédures-de-vérification-santé-du-système)
5. [Sauvegarde et restauration](#5-sauvegarde-et-restauration)
6. [Supervision](#6-supervision)
7. [Résolution d'incidents (troubleshooting)](#7-résolution-dincidents-troubleshooting)
8. [Sécurité](#8-sécurité)

---

## 1. Informations générales

### 1.1 Description du projet

Industrialisation et déploiement de l'application **Online Boutique** (boutique e-commerce
de démonstration, 11 microservices polyglottes) sur un cluster Kubernetes, avec chaîne
CI/CD complète, sauvegardes, supervision et sécurisation.

### 1.2 Architecture en bref

| Élément | Détail |
|---|---|
| Hyperviseur | Proxmox VE 8.4 — nœud `mai25-continu-devops-theme-park` |
| Cluster | Kubernetes v1.34.7 (kubeadm), CNI Calico |
| Master | VM 100 — debian-01 — 192.168.100.11 — 2 vCPU / 4 Go / 100 Go |
| Worker 1 | VM 101 — debian-02 — 192.168.100.12 — 4 vCPU / 8 Go / 300 Go |
| Worker 2 | VM 102 — debian-03 — 192.168.100.13 — 4 vCPU / 8 Go / 300 Go |
| Réseau nœuds | 192.168.100.0/24 — passerelle 192.168.100.1 — bridge vmbr1 |
| Réseau pods | 192.168.0.0/16 (Calico) |
| Load Balancer | MetalLB — pool `themepark-pool` — 192.168.100.240 à .250 |

Se référer aux diagrammes d'architecture (infrastructure, Kubernetes, pipeline CI/CD)
pour la vue détaillée.

### 1.3 Namespaces

| Catégorie | Namespaces |
|---|---|
| Applicatif | online-boutique-dev, online-boutique-staging, online-boutique-prod |
| Plateforme | ingress-nginx, metallb-system, cert-manager, velero, minio, monitoring |
| Exposition | cloudflare, cloudflare-quick-tunnels |
| Système | kube-system, kube-node-lease, kube-public, default |

### 1.4 Dépôt et CI/CD

| Élément | Détail |
|---|---|
| Dépôt GitLab | themeparkmai25 / Online BoutiqueMai2025 |
| Pipeline | `.gitlab-ci.yml` (racine) — 20 stages, 24 jobs |
| Branche principale | main |

### 1.5 Équipe

Projet réalisé en équipe (Glory, Cyril, Denis, John). Toute modification du dépôt
ou du cluster partagé doit être coordonnée avec l'équipe.

---

## 2. Procédures d'accès

### 2.1 Accès à l'hyperviseur Proxmox

Interface web : `https://62.210.88.147:8006`
Se connecter avec le compte root du nœud. Le **Shell** est accessible depuis :
nœud `mai25-continu-devops-theme-park` → onglet **Shell**.

### 2.2 Accès au master Kubernetes

Depuis le Shell Proxmox (connecté en root) :

```bash
ssh cyril@192.168.100.11
```

On arrive sur `cyril@debian-01`, le nœud control-plane. Toutes les commandes `kubectl`
se lancent depuis ce nœud.

### 2.3 Utilisation de kubectl

`kubectl` requiert les privilèges (préfixer par `sudo`) :

```bash
sudo kubectl get nodes
sudo kubectl get pods -A
```

### 2.4 Accès aux VMs depuis Proxmox (lignes de commande)

```bash
qm list                 # liste des VMs, RAM, statut
qm config 100           # configuration détaillée d'une VM (ex : VM 100)
```

---

## 3. Procédures de déploiement

### 3.1 Déclencher le pipeline

Le pipeline se déclenche automatiquement à chaque `git push` sur la branche `main`,
ou manuellement via l'interface GitLab (**Build → Pipelines → Run pipeline**).

### 3.2 Les phases du pipeline (rappel)

1. **Validation** — vérification syntaxe (Terraform, Ansible)
2. **Infrastructure** — Terraform crée les VMs, Ansible installe Kubernetes
3. **Plateforme** — MinIO, Velero, cert-manager
4. **Application** — build des 11 images, scan Trivy, déploiement dev → staging → prod
5. **Exposition & supervision** — Cloudflare Tunnel, monitoring

### 3.3 Déploiement en dev

Le déploiement en `online-boutique-dev` est **automatique** lorsque le pipeline s'exécute
sur main (stage `deploy_dev`, job `app:deploy-dev`).

### 3.4 Promotion en staging et prod (déploiements manuels)

Les déploiements en staging et prod sont **manuels** (Continuous Delivery avec contrôle humain) :

1. Dans le pipeline GitLab, repérer le job `app:deploy-staging` (stage `deploy_staging`)
2. Cliquer sur le bouton **play** (▶) pour déclencher
3. Après vérification staging, faire de même pour `app:deploy-prod`

### 3.5 Vérifier qu'un déploiement a réussi

```bash
# Vérifier le rollout du frontend (exemple en dev)
sudo kubectl rollout status deployment/frontend -n online-boutique-dev --timeout=300s

# Vérifier tous les pods d'un environnement
sudo kubectl get pods -n online-boutique-dev
sudo kubectl get pods -n online-boutique-prod
```

Tous les pods applicatifs doivent être en `Running` avec READY `1/1`.

---

## 4. Procédures de vérification (santé du système)

### 4.1 État des nœuds

```bash
sudo kubectl get nodes -o wide
```

Les 3 nœuds doivent être `Ready`. Vérifier la version (v1.34.7) et le runtime (containerd).

### 4.2 État global des pods

```bash
sudo kubectl get pods -A
```

Points de contrôle :
- Pods applicatifs (online-boutique-*) : `Running` 1/1
- Pods plateforme : `Running`
- Jobs de maintenance (kopia, velero) : `Completed` est NORMAL (tâche terminée)

### 4.3 Vérifier les composants de plateforme

```bash
sudo kubectl get pods -n ingress-nginx      # porte d'entrée
sudo kubectl get pods -n metallb-system     # load balancer
sudo kubectl get pods -n cert-manager       # TLS
sudo kubectl get pods -n velero             # sauvegardes
sudo kubectl get pods -n minio              # stockage S3
sudo kubectl get pods -n monitoring         # supervision
```

### 4.4 Vérifier les composants système (kube-system)

```bash
sudo kubectl get pods -n kube-system
```

Vérifier : Calico (controller + 1 node par nœud), CoreDNS (x2), etcd, kube-apiserver,
kube-scheduler, kube-controller-manager, kube-proxy (1 par nœud).

### 4.5 Vérifier les services exposés (MetalLB)

```bash
sudo kubectl get svc -A | grep LoadBalancer
sudo kubectl get ipaddresspool -n metallb-system -o yaml | grep -A 3 addresses
```

---

## 5. Sauvegarde et restauration

### 5.1 Principe

Les sauvegardes sont gérées par **Velero** (moteur Kopia) et stockées dans **MinIO**
(stockage objet S3 local). Une sauvegarde quotidienne automatique est planifiée.

### 5.2 Vérifier les sauvegardes existantes

```bash
sudo kubectl get backups -n velero
sudo kubectl get schedules -n velero
```

Vérifier la présence de sauvegardes quotidiennes (planification `0 2 * * *`, rétention 168h / 7 jours).

### 5.3 Déclencher une sauvegarde manuelle

```bash
# (Si le binaire velero est disponible)
velero backup create sauvegarde-manuelle-$(date +%Y%m%d) --include-namespaces online-boutique-prod
```

### 5.4 Restaurer depuis une sauvegarde (PRA)

```bash
# Lister les sauvegardes disponibles
sudo kubectl get backups -n velero

# Restaurer (avec le binaire velero)
velero restore create --from-backup <nom-de-la-sauvegarde>

# Suivre la restauration
velero restore describe <nom-de-la-restauration>
```

### 5.5 Vérifier le stockage MinIO

```bash
sudo kubectl get pods -n minio              # minio-0 doit être Running
sudo kubectl get pvc -n minio               # le volume persistant
```

MinIO est un **StatefulSet** (minio-0) avec stockage persistant : ses données
(les sauvegardes) survivent aux redémarrages de pod.

---

## 6. Supervision

### 6.1 Composants de monitoring

La stack **kube-prometheus** est déployée dans le namespace `monitoring` :
Prometheus (collecte), Grafana (dashboards), Alertmanager (alertes),
node-exporters (métriques par nœud, DaemonSet), kube-state-metrics.

### 6.2 Vérifier l'état de la supervision

```bash
sudo kubectl get pods -n monitoring
```

### 6.3 Accéder à Grafana

**Option A — Port-forward (accès local depuis le master) :**

```bash
sudo kubectl port-forward -n monitoring svc/monitoring-grafana 3000:80
# puis accéder à http://localhost:3000
```

**Option B — Via les quick-tunnels Cloudflare :**
Le namespace `cloudflare-quick-tunnels` expose Grafana publiquement (voir avec Denis
pour l'URL active). Récupérable via l'artefact `quick-tunnel-urls.txt` du pipeline.

### 6.4 Accéder à Prometheus

```bash
sudo kubectl port-forward -n monitoring svc/prometheus-monitoring-kube-prometheus-prometheus 9090:9090
# puis http://localhost:9090
```

### 6.5 Consulter les logs d'un pod

```bash
sudo kubectl logs -n online-boutique-dev <nom-du-pod>
sudo kubectl logs -n online-boutique-dev deployment/frontend --tail=100
```

---

## 7. Résolution d'incidents (troubleshooting)

### 7.1 Un pod ne démarre pas

```bash
# Décrire le pod pour voir les événements
sudo kubectl describe pod <nom-du-pod> -n <namespace>

# Consulter les logs
sudo kubectl logs <nom-du-pod> -n <namespace>
```

Causes fréquentes : image introuvable (ImagePullBackOff), ressources insuffisantes
(Pending), erreur applicative (CrashLoopBackOff).

### 7.2 Un nœud passe en NotReady

```bash
sudo kubectl get nodes
sudo kubectl describe node <nom-du-nœud>
```

Vérifier : le nœud est-il allumé (Proxmox) ? Calico tourne-t-il dessus ?
La connectivité réseau est-elle OK ?

### 7.3 etcd instable / redémarrages répétés

**Incident rencontré sur ce projet :** au démarrage, le master n'avait que 2 Go de RAM,
insuffisant pour etcd (très sensible à la mémoire), provoquant des redémarrages.

**Résolution appliquée :** augmentation de la RAM du master à 4 Go.
Depuis, etcd est stable (le compteur de restarts est historique, ne s'incrémente plus).

```bash
# Vérifier l'état d'etcd
sudo kubectl get pods -n kube-system | grep etcd
# La colonne RESTARTS élevée = historique ; vérifier que l'AGE est stable
```

### 7.4 L'application ne répond plus

```bash
# 1. Vérifier les pods du frontend
sudo kubectl get pods -n online-boutique-prod | grep frontend

# 2. Vérifier le rollout
sudo kubectl rollout status deployment/frontend -n online-boutique-prod

# 3. Test interne (smoke test)
sudo kubectl -n online-boutique-prod run smoke-test --rm -i --restart=Never \
  --image=curlimages/curl:8.9.1 -- curl -fsS http://frontend/

# 4. Vérifier l'ingress
sudo kubectl get ingress -n online-boutique-prod
```

### 7.5 Le pipeline GitLab échoue

- **Erreur "needs job X but it does not exist"** : un job dépend (needs) d'un job qui
  ne se déclenche pas pour ce type de commit. Solution : ajouter `optional: true` sur
  la dépendance concernée. Appliqué sur les 14 dépendances envers `terraform:outputs`,
  pour que tout commit hors infrastructure (ex : documentation) ne bloque plus le pipeline.
- **Erreur YAML** : utiliser le **Pipeline editor** GitLab pour valider la syntaxe.
- **Job en échec** : consulter les logs du job dans GitLab (Build → Pipelines → job).

### 7.6 Redémarrer un déploiement (rollout restart)

```bash
sudo kubectl rollout restart deployment/<nom> -n <namespace>
```

### 7.7 Revenir à une version précédente (rollback)

```bash
sudo kubectl rollout undo deployment/<nom> -n <namespace>
```

---

## 8. Sécurité

### 8.1 Scan de vulnérabilités (Trivy)

Le job `app:trivy-scan-images` (stage `security_scan`) scanne les 11 images après le build,
sur les sévérités HIGH et CRITICAL, en mode informatif (ne bloque pas le pipeline).

**Consulter les résultats :**
- Logs du job dans GitLab (Build → Pipelines → stage `security_scan` → `app:trivy-scan-images`)
- Rapports archivés en artefacts (`trivy-reports/`)

### 8.2 Politiques réseau (NetworkPolicy)

Une NetworkPolicy `allow-intra-namespace-and-ingress` est appliquée sur
`online-boutique-dev`. Elle autorise explicitement les communications intra-namespace,
le trafic depuis ingress-nginx et depuis monitoring.

```bash
sudo kubectl get networkpolicies -n online-boutique-dev
sudo kubectl describe networkpolicy allow-intra-namespace-and-ingress -n online-boutique-dev
```

Appliquées par Calico (CNI). Principe du moindre privilège.

### 8.3 Certificats TLS (cert-manager)

cert-manager gère les certificats TLS via une CA locale (réseau privé).

```bash
sudo kubectl get clusterissuers
sudo kubectl get certificates -A
```

Tous les certificats doivent être `READY: True`.

### 8.4 Autoscaling (HPA)

Un HPA `frontend-hpa` est configuré sur le frontend (dev), entre 1 et 5 réplicas,
cible CPU 50%.

```bash
sudo kubectl get hpa -n online-boutique-dev
```

**Note :** l'autoscaling effectif nécessite le metrics-server (non installé) ;
les métriques apparaissent en `<unknown>` tant qu'il n'est pas déployé.

### 8.5 Gestion des secrets

Les secrets (mots de passe, tokens) sont gérés via les **variables CI/CD** de GitLab
(Settings → CI/CD → Variables), jamais en clair dans le dépôt. Les clés SSH
sont injectées dans les jobs via des variables protégées.

### 8.6 Bonnes pratiques

- Ne jamais committer de secret en clair dans le dépôt.
- Coordonner toute modification du cluster partagé avec l'équipe.
- Travailler via le dépôt Git (GitOps) pour tracer les changements.
- Vérifier l'état du pipeline après chaque push.

---

## Annexe — Commandes de référence rapide

```bash
# ACCÈS
ssh cyril@192.168.100.11                          # master depuis Proxmox

# ÉTAT
sudo kubectl get nodes -o wide                    # nœuds
sudo kubectl get pods -A                          # tous les pods
sudo kubectl get pods -n online-boutique-prod     # pods prod

# DÉPLOIEMENT
sudo kubectl rollout status deployment/frontend -n online-boutique-prod
sudo kubectl rollout restart deployment/frontend -n online-boutique-prod
sudo kubectl rollout undo deployment/frontend -n online-boutique-prod

# SAUVEGARDE
sudo kubectl get backups -n velero                # sauvegardes
sudo kubectl get schedules -n velero              # planifications

# SÉCURITÉ
sudo kubectl get networkpolicies -n online-boutique-dev
sudo kubectl get hpa -n online-boutique-dev
sudo kubectl get certificates -A

# SUPERVISION
sudo kubectl port-forward -n monitoring svc/monitoring-grafana 3000:80
sudo kubectl logs -n <namespace> <pod>

# DIAGNOSTIC
sudo kubectl describe pod <pod> -n <namespace>
sudo kubectl describe node <nœud>
```

---

*Fin du runbook.*