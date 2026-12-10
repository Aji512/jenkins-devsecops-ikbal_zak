#!/usr/bin/env bash
# Fabrique un kubeconfig pour Jenkins à partir du compte de service jenkins-deployer
# (droits limités au namespace demo). Usage : sudo ./make-kubeconfig.sh /root/kubeconfig-jenkins.yaml
set -euo pipefail
OUT="${1:-kubeconfig-jenkins.yaml}"
NS=demo
SA=jenkins-deployer
K="k3s kubectl"

# Le token est rempli par Kubernetes quelques secondes après la création du secret
TOKEN=""
for _ in $(seq 1 30); do
  TOKEN=$($K -n "$NS" get secret "$SA-token" -o jsonpath='{.data.token}' 2>/dev/null | base64 -d || true)
  [ -n "$TOKEN" ] && break
  sleep 2
done
[ -n "$TOKEN" ] || { echo "Token introuvable pour $SA" >&2; exit 1; }

CA=$($K -n "$NS" get secret "$SA-token" -o jsonpath='{.data.ca\.crt}')

umask 077
cat > "$OUT" <<KCFG
apiVersion: v1
kind: Config
clusters:
- name: k3s-lab
  cluster:
    server: https://127.0.0.1:6443
    certificate-authority-data: $CA
users:
- name: $SA
  user:
    token: $TOKEN
contexts:
- name: jenkins@demo
  context: {cluster: k3s-lab, namespace: $NS, user: $SA}
current-context: jenkins@demo
KCFG
echo "kubeconfig écrit dans $OUT"
