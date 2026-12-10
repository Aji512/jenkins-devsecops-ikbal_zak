output "vm_name" {
  description = "Nom de la VM créée."
  value       = vsphere_virtual_machine.devsecops.name
}

output "devsecops_ip" {
  description = "IP remontée par VMware Tools (à mettre dans l'inventaire Ansible)."
  value       = vsphere_virtual_machine.devsecops.default_ip_address
}

output "vm_uuid" {
  description = "UUID vSphere de la VM (change à chaque reconstruction, utile pour le postmortem)."
  value       = vsphere_virtual_machine.devsecops.uuid
}

output "ansible_ssh" {
  description = "Commande pour tester l'accès SSH avant de lancer Ansible."
  value       = "ssh ${var.vm_admin_user}@${vsphere_virtual_machine.devsecops.default_ip_address}"
}
