############################################
# 1. Lecture de l'inventaire existant (rien n'est créé ici)
############################################
data "vsphere_datacenter" "dc" {
  name = var.vsphere_datacenter
}

data "vsphere_host" "host" {
  name          = var.vsphere_host
  datacenter_id = data.vsphere_datacenter.dc.id
}

data "vsphere_datastore" "ds" {
  name          = var.vsphere_datastore
  datacenter_id = data.vsphere_datacenter.dc.id
}

data "vsphere_network" "net" {
  name          = var.vsphere_network
  datacenter_id = data.vsphere_datacenter.dc.id
}

############################################
# 2. Lecture des caractéristiques de l'OVA Ubuntu
############################################
data "vsphere_ovf_vm_template" "ubuntu" {
  name              = "${var.vm_name}-ovf"
  disk_provisioning = "thin"
  resource_pool_id  = data.vsphere_host.host.resource_pool_id
  datastore_id      = data.vsphere_datastore.ds.id
  host_system_id    = data.vsphere_host.host.id
  remote_ovf_url    = var.ubuntu_ova_local_path == null ? var.ubuntu_ova_remote_url : null
  local_ovf_path    = var.ubuntu_ova_local_path

  # L'OVA Ubuntu a une carte nommée "VM Network" : on la branche sur notre port group
  ovf_network_map = {
    "VM Network" = data.vsphere_network.net.id
  }
}

############################################
# 3. Cloud-init : utilisateur + clé SSH + IP fixe
#    Passé par les « guestinfo » VMware (datasource VMware de cloud-init).
#    Pas de propriétés vApp : sur un ESXi SANS vCenter, elles ne sont jamais
#    transmises à la VM (l'environnement OVF est généré par vCenter).
############################################
locals {
  meta_data = templatefile("${path.module}/templates/meta-data.yaml.tftpl", {
    instance_id  = var.vm_name
    hostname     = var.vm_hostname
    ipv4_address = var.vm_ipv4_address
    ipv4_prefix  = var.vm_ipv4_prefix
    ipv4_gateway = var.vm_ipv4_gateway
    dns_servers  = var.vm_dns_servers
  })

  user_data = templatefile("${path.module}/templates/user-data.yaml.tftpl", {
    hostname       = var.vm_hostname
    admin_user     = var.vm_admin_user
    ssh_public_key = trimspace(var.ssh_public_key)
  })
}

############################################
# 4. La VM devsecops (Jenkins, SonarQube, k3s)
############################################
resource "vsphere_virtual_machine" "devsecops" {
  name             = var.vm_name
  datacenter_id    = data.vsphere_datacenter.dc.id
  host_system_id   = data.vsphere_host.host.id
  resource_pool_id = data.vsphere_host.host.resource_pool_id
  datastore_id     = data.vsphere_datastore.ds.id
  folder           = var.vsphere_folder

  num_cpus = var.vm_cpus
  memory   = var.vm_memory_mb

  # Valeurs reprises de l'OVA pour rester compatibles
  guest_id          = data.vsphere_ovf_vm_template.ubuntu.guest_id
  firmware          = data.vsphere_ovf_vm_template.ubuntu.firmware
  scsi_type         = data.vsphere_ovf_vm_template.ubuntu.scsi_type
  nested_hv_enabled = data.vsphere_ovf_vm_template.ubuntu.nested_hv_enabled

  dynamic "network_interface" {
    for_each = data.vsphere_ovf_vm_template.ubuntu.ovf_network_map
    content {
      network_id = network_interface.value
    }
  }

  # Agrandit le disque de l'OVA (~10 Go) à la taille voulue
  disk {
    label            = "disk0"
    size             = var.vm_disk_gb
    thin_provisioned = true
  }

  ovf_deploy {
    allow_unverified_ssl_cert = var.vsphere_allow_unverified_ssl
    remote_ovf_url            = var.ubuntu_ova_local_path == null ? var.ubuntu_ova_remote_url : null
    local_ovf_path            = var.ubuntu_ova_local_path
    disk_provisioning         = "thin"
    ovf_network_map           = data.vsphere_ovf_vm_template.ubuntu.ovf_network_map
  }

  # Cloud-init lit ces clés au 1er démarrage (datasource VMware)
  extra_config = {
    "guestinfo.metadata"          = base64gzip(local.meta_data)
    "guestinfo.metadata.encoding" = "gzip+base64"
    "guestinfo.userdata"          = base64gzip(local.user_data)
    "guestinfo.userdata.encoding" = "gzip+base64"
  }

  # On attend que VMware Tools (open-vm-tools, inclus dans l'image) remonte une IP
  wait_for_guest_net_timeout = 10
  wait_for_guest_ip_timeout  = 10

  lifecycle {
    # cloud-init ne sert qu'au premier boot : changer ces valeurs ne doit pas
    # modifier une VM qui tourne (pour les appliquer : destroy puis apply)
    ignore_changes = [extra_config]
  }
}
