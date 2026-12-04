terraform {
  required_version = ">= 1.5"
}

module "gcp" {
  source = "../../providers/gcp"

  context                 = var.context
  metadata                = var.metadata
  gpu                     = var.gpu
  gke_deletion_protection = var.gke_deletion_protection
  workload_identity       = var.workload_identity
  subnet_cidr             = var.subnet_cidr
  pods_cidr               = var.pods_cidr
  services_cidr           = var.services_cidr
  bucket_name             = var.bucket_name
  bucket_location         = var.bucket_location
}
