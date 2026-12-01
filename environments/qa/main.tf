terraform {
  required_version = ">= 1.5"
}

module "gcp" {
  source = "../../providers/gcp"

  context       = var.context
  metadata      = var.metadata
  gpu           = var.gpu
  subnet_cidr   = "10.11.0.0/16"
  pods_cidr     = "10.21.0.0/16"
  services_cidr = "10.31.0.0/16"
}