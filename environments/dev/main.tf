terraform {
  required_version = ">= 1.5"
}

module "gcp" {
  source = "../../providers/gcp"

  context                      = var.context
  metadata                     = var.metadata
  gpu                          = var.gpu
  gke_location                 = var.context.region
  deployment_mode              = "gke"
  enable_gpu_vm                = false
  enable_gke_node_iap_ssh      = true
  min_gpu_node_count           = 1
  gpu_pool_autoscaling_enabled = true
  gpu_pool_spot                = true
  gpu_disk_size_gb             = 200
  gpu_disk_type                = "pd-standard"
  gpu_node_locations           = [
    "asia-south1-a",
    "asia-south1-b",
    "asia-south1-c",
  ]
  bucket_name                  = "aipl-storage"
  bucket_location              = var.context.region
  subnet_cidr                  = "10.10.0.0/16"
  pods_cidr                    = "10.20.0.0/16"
  services_cidr                = "10.30.0.0/16"
}