# Procédure pas à pas

Toutes les commandes se lancent **depuis la VM contrôle** (`ssh -p 2222 zakarya@172.16.20.138`), sauf mention contraire. Rien ici ne touche au 1er projet : autre dossier, autre state Terraform, autre VM.

## 1. Créer la VM devsecops (Terraform)

```bash
ping -c 2 10.20.20.20                 # ne doit RIEN répondre (IP libre)
cd ~ && git clone https://github.com/Aji512/jenkins-devsecops-ikbal_zak.git devsecops
cd ~/devsecops/infra/terraform
cp terraform.tfvars.example terraform.tfvars
source ~/.config/iac/heal.env         # identifiants ESXi (TF_VAR_*) du 1er projet
terraform init
terraform plan                        # doit annoncer : 1 to add, 0 to change, 0 to destroy
terraform apply
ssh ubuntu@10.20.20.20 'hostname; ip -4 -br a; cloud-init status --wait'
```

## 2. Tout installer (Ansible, ~15 min)

```bash
cd ~/devsecops/infra/ansible
cp inventory/hosts.ini.example inventory/hosts.ini
cp inventory/group_vars/devsecops/vault.yml.example inventory/group_vars/devsecops/vault.yml
nano inventory/group_vars/devsecops/vault.yml      # choisir 2 mots de passe
ansible-vault encrypt inventory/group_vars/devsecops/vault.yml
ansible-galaxy collection install -r requirements.yml -p collections
ansible devsecops -m ping
ansible-playbook site.yml
```

## 3. Ouvrir les interfaces depuis le PC

Sur le PC (PowerShell), un seul tunnel pour tout :

```bash
ssh -p 2222 -L 8080:10.20.20.20:8080 -L 9000:10.20.20.20:9000 -L 30080:10.20.20.20:30080 -L 30300:10.20.20.20:30300 -L 30090:10.20.20.20:30090 zakarya@172.16.20.138
```

Jenkins : http://localhost:8080, SonarQube : http://localhost:9000, appli : http://localhost:30080, Grafana : http://localhost:30300, Prometheus : http://localhost:30090.

## 4. SonarQube

1. Se connecter avec admin / admin, changer le mot de passe.
2. **My Account > Security** : générer un jeton de type *Global Analysis Token*, nom `jenkins`. Le copier (il ne s'affiche qu'une fois).
3. **Administration > Configuration > General Settings > Security** (ou recherche `sonar.validateWebhooks.allowedAddresses`) : ajouter `10.20.20.20`. Depuis la version 26.x, SonarQube refuse par défaut les webhooks vers une adresse privée (protection SSRF) ; on autorise uniquement Jenkins.
4. **Administration > Configuration > Webhooks > Create** : nom `jenkins`, URL `http://10.20.20.20:8080/sonarqube-webhook/`.

## 5. Jenkins

1. Mot de passe initial : `ssh ubuntu@10.20.20.20 sudo cat /var/lib/jenkins/secrets/initialAdminPassword`
2. *Install suggested plugins*, puis créer un compte admin nominatif (zakarya).
3. **Manage Jenkins > Plugins > Available** : installer **SonarQube Scanner**. Redémarrer.
4. **Manage Jenkins > Nodes > Built-In Node > Configure** : Labels = `linux-docker`.
5. **Manage Jenkins > Credentials > System > Global > Add Credentials**, trois fois :
   - *Username with password*, ID `docker-registry` : utilisateur Docker Hub + jeton d'accès Docker Hub (Read & Write).
   - *Secret text*, ID `sonar-token` : le jeton SonarQube.
   - *Secret file*, ID `kubeconfig-lab` : le fichier obtenu par `ssh ubuntu@10.20.20.20 sudo cat /root/kubeconfig-jenkins.yaml` (copier le texte dans un fichier sur le PC puis l'envoyer).
6. **Manage Jenkins > System > SonarQube servers** : cocher *Environment variables*, Add SonarQube, Name `SonarQube`, URL `http://127.0.0.1:9000`, token `sonar-token`.
7. **New Item** `devsecops`, type *Pipeline* :
   - *Build Triggers* : Poll SCM, `H/2 * * * *`
   - *Pipeline* : Pipeline script from SCM, Git, `https://github.com/Aji512/jenkins-devsecops-ikbal_zak.git`, branche `*/main`, Script Path `Jenkinsfile`.
8. **Build Now**.

## 6. Recette

| Scénario | Comment | Résultat attendu |
|---|---|---|
| Push sur main | modifier le message dans `app.py` et pousser | pipeline lancé en ≤ 2 min, nouvelle version sur :30080 |
| Test KO | changer `"ok"` en `"ko"` dans `/health` | rouge à « Tests », rien n'est publié |
| Quality Gate KO | SonarQube : Quality Gate stricte (voir docs) | rouge à « SonarQube » |
| Trivy KO | ajouter `PyYAML==5.3.1` dans requirements.txt | rouge à « Scan Trivy », pas de push |
| Version valide | build vert | `sudo kubectl -n demo get pods` : 3 pods Ready, /health répond |
| Pod supprimé | `sudo kubectl -n demo delete pod <nom>` | un nouveau pod est recréé tout seul |
| Version défectueuse | faire répondre /health en 500 | rollout bloqué, rollback automatique, l'ancienne version reste en ligne |
| Supervision | Grafana > Dashboards > Kubernetes / Compute Resources / Namespace (Pods), namespace demo | métriques visibles, alerte `WebPodsIndisponibles` si on supprime des pods |

## 7. Rollback à la main

```bash
ssh ubuntu@10.20.20.20
sudo kubectl -n demo rollout history deployment/web
sudo kubectl -n demo rollout undo deployment/web                 # version précédente
sudo kubectl -n demo rollout undo deployment/web --to-revision=3 # version précise
sudo kubectl -n demo rollout status deployment/web
```
