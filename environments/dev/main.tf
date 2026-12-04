terraform {
  required_version = ">= 1.5"
}

module "gcp" {
  source = "../../providers/gcp"

  context                      = var.context
  metadata                     = var.metadata
  gpu                          = var.gpu
  gke_deletion_protection      = var.gke_deletion_protection
  gke_location                 = var.context.region
  deployment_mode              = "gke"
  enable_gpu_vm                = false
  enable_gke_node_iap_ssh      = true
  min_gpu_node_count           = 1
  gpu_pool_autoscaling_enabled = true
  gpu_pool_spot                = true
  gpu_disk_size_gb             = 200
  gpu_disk_type                = "pd-standard"
  gpu_node_locations = [
    "asia-south1-a",
    "asia-south1-b",
    "asia-south1-c",
  ]
  bucket_name       = var.bucket_name
  bucket_location   = var.bucket_location
  subnet_cidr       = var.subnet_cidr
  pods_cidr         = var.pods_cidr
  services_cidr     = var.services_cidr
  workload_identity = var.workload_identity
}