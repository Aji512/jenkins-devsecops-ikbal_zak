# Aucun identifiant ici : tout vient des variables, remplies par
#   - des variables d'environnement  TF_VAR_vsphere_user / TF_VAR_vsphere_password
#   - ou un fichier terraform.tfvars (ignoré par git)
provider "vsphere" {
  vsphere_server       = var.vsphere_server # IP/FQDN du vCenter OU de l'ESXi
  user                 = var.vsphere_user
  password             = var.vsphere_password
  allow_unverified_ssl = var.vsphere_allow_unverified_ssl
}
