terraform {
  required_version = ">= 1.6"

  required_providers {
    # Provider officiel VMware (marche avec vCenter ET, en partie, avec un ESXi seul).
    # Si "terraform init" ne trouve pas "vmware/vsphere", remplacer par "hashicorp/vsphere".
    vsphere = {
      source  = "vmware/vsphere"
      version = "~> 2.17"
    }
  }
}
