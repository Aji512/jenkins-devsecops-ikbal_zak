############################################
# Connexion à l'hyperviseur (sans secret)
############################################
variable "vsphere_server" {
  description = "Adresse du vCenter ou de l'ESXi standalone (ex : esxi01.ecole.local)."
  type        = string
}

variable "vsphere_user" {
  description = "Compte de connexion. Passer par TF_VAR_vsphere_user."
  type        = string
  sensitive   = true
}

variable "vsphere_password" {
  description = "Mot de passe. Passer par TF_VAR_vsphere_password, JAMAIS en dur."
  type        = string
  sensitive   = true
}

variable "vsphere_allow_unverified_ssl" {
  description = "true si le certificat de l'ESXi/vCenter est auto-signé (cas courant en labo)."
  type        = bool
  default     = true
}

############################################
# Où poser la VM dans l'inventaire
############################################
variable "vsphere_datacenter" {
  description = "Nom du datacenter. Sur un ESXi seul, c'est toujours 'ha-datacenter'."
  type        = string
  default     = "ha-datacenter"
}

variable "vsphere_host" {
  description = "Nom de l'hôte ESXi tel qu'il apparaît dans l'inventaire. null = l'unique hôte (cas ESXi standalone)."
  type        = string
  default     = null
}

variable "vsphere_datastore" {
  description = "Datastore où créer le disque (ex : datastore1)."
  type        = string
}

variable "vsphere_network" {
  description = "Port group où brancher la VM (ex : 'VM Network')."
  type        = string
  default     = "VM Network"
}

variable "vsphere_folder" {
  description = "Dossier VM (vCenter uniquement). Laisser null sur un ESXi seul."
  type        = string
  default     = null
}

############################################
# Image de base Ubuntu (OVA cloud officielle)
############################################
variable "ubuntu_ova_remote_url" {
  description = "URL de l'OVA cloud Ubuntu. Mettre null si on utilise un fichier local."
  type        = string
  default     = "https://cloud-images.ubuntu.com/releases/noble/release/ubuntu-24.04-server-cloudimg-amd64.ova"
}

variable "ubuntu_ova_local_path" {
  description = "Chemin local de l'OVA sur la VM contrôle (plus rapide/fiable si internet lent). Prioritaire si renseigné."
  type        = string
  default     = null
}

############################################
# La VM devsecops
############################################
variable "vm_name" {
  description = "Nom de la VM dans l'hyperviseur."
  type        = string
  default     = "devsecops"
}

variable "vm_hostname" {
  description = "Nom d'hôte Linux."
  type        = string
  default     = "devsecops"
}

variable "vm_cpus" {
  description = "Nombre de vCPU."
  type        = number
  default     = 4
}

variable "vm_memory_mb" {
  description = "RAM en Mo."
  type        = number
  default     = 16384
}

variable "vm_disk_gb" {
  description = "Taille du disque système en Go (l'OVA Ubuntu fait ~10 Go, on agrandit)."
  type        = number
  default     = 60

  validation {
    condition     = var.vm_disk_gb >= 10
    error_message = "Le disque doit faire au moins 10 Go (taille de l'image Ubuntu)."
  }
}

############################################
# Réseau de la VM (IP fixe = même adresse après reconstruction)
############################################
variable "vm_ipv4_address" {
  description = "IP fixe de la VM (ex : 192.168.10.50). null = DHCP."
  type        = string
  default     = null
}

variable "vm_ipv4_prefix" {
  description = "Masque en notation CIDR (24 = 255.255.255.0)."
  type        = number
  default     = 24
}

variable "vm_ipv4_gateway" {
  description = "Passerelle par défaut."
  type        = string
  default     = null
}

variable "vm_dns_servers" {
  description = "Serveurs DNS."
  type        = list(string)
  default     = ["1.1.1.1", "9.9.9.9"]
}

############################################
# Accès SSH pour Ansible (clé PUBLIQUE uniquement)
############################################
variable "vm_admin_user" {
  description = "Utilisateur créé par cloud-init, utilisé ensuite par Ansible (sudo sans mot de passe, clé SSH)."
  type        = string
  default     = "ubuntu"
}

variable "ssh_public_key" {
  description = "Contenu de la clé SSH PUBLIQUE (ex : TF_VAR_ssh_public_key=\"$(cat ~/.ssh/id_ed25519.pub)\")."
  type        = string
}
