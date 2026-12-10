# Chaîne CI/CD Jenkins DevSecOps

À chaque `git push` sur `main`, Jenkins teste l'application, fait analyser le code par SonarQube, construit l'image Docker, la fait scanner par Trivy, la publie sur Docker Hub et la déploie sur Kubernetes (k3s). Si une étape échoue, rien n'est publié. Si le déploiement échoue, Jenkins revient tout seul à la version précédente.

Projet indépendant du 1er projet (reconstruction de la VM de supervision) : autre dépôt, autre VM, autre state Terraform.

## Schéma

```
 Développeur ──git push──> GitHub (code + Jenkinsfile)
                              │  Jenkins interroge GitHub toutes les 2 min (Poll SCM)
                              ▼
 ┌──────────────────── VM devsecops 10.20.20.20 (Ubuntu 24.04, VLAN APP) ────────────────────┐
 │ Jenkins :8080                                                                              │
 │   1. Tests pytest ─> 2. SonarQube :9000 (Quality Gate) ─> 3. docker build                  │
 │   4. Trivy (HIGH/CRITICAL = stop) ─> 5. push Docker Hub ─> 6. déploiement k3s ─> 7. curl   │
 │                                                     │                                      │
 │ k3s, namespace demo : 3 pods "web" + service :30080 <┘  (rollback auto si échec)           │
 │ namespace monitoring : Prometheus :30090, Grafana :30300, Alertmanager                     │
 └────────────────────────────────────────────────────────────────────────────────────────────┘
```

## Contenu

| Dossier / fichier | Rôle |
|---|---|
| `app.py`, `tests/` | Application Flask (`/`, `/health`, `/metrics`) et ses tests |
| `Dockerfile` | Image Python slim, utilisateur non root |
| `Jenkinsfile` | Le pipeline (7 étapes) |
| `sonar-project.properties` | Réglages de l'analyse SonarQube |
| `kubernetes/` | Deployment (3 replicas, probes /health), Service, droits RBAC de Jenkins, ServiceMonitor, alertes |
| `infra/terraform/` | Création de la VM sur l'ESXi (state séparé du 1er projet) |
| `infra/ansible/` | Installation de Docker, Jenkins, SonarQube, Trivy, k3s, Prometheus/Grafana |
| `scripts/make-kubeconfig.sh` | kubeconfig limité au namespace demo pour Jenkins |
| `docs/procedure.md` | Procédure complète pas à pas |

## Secrets

Aucun secret dans git. Les identifiants ESXi passent par `TF_VAR_*`, les mots de passe PostgreSQL et Grafana par `ansible-vault`, et le jeton Docker Hub, le jeton SonarQube et le kubeconfig sont rangés dans les Credentials de Jenkins.

## Limites

Simplifications par rapport au sujet (1 journée au lieu de 5 à 8) : une seule VM au lieu de 4, k3s mono-nœud au lieu de kubeadm, le contrôleur Jenkins sert aussi d'agent (label `linux-docker`), Poll SCM au lieu d'un webhook, pas de déploiement Azure (présenté comme évolution).
