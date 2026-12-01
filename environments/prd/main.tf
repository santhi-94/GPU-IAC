terraform {
  required_version = ">= 1.5"
}

module "gcp" {
  source = "../../providers/gcp"

  context       = var.context
  metadata      = var.metadata
  gpu           = var.gpu
  subnet_cidr   = "10.12.0.0/16"
  pods_cidr     = "10.22.0.0/16"
  services_cidr = "10.32.0.0/16"
}