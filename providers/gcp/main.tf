terraform {
  required_version = ">= 1.5"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 6.0"
    }
  }
}

provider "google" {
  project = var.context.project_id
  region  = var.context.region
}

locals {
  name_prefix  = "${lower(var.context.team_name)}-${lower(var.context.business_unit)}-gke"
  gke_location = var.gke_location == null ? var.context.zone : var.gke_location

  labels = {
    environment   = var.context.environment
    application   = lower(var.context.application)
    team          = lower(var.context.team_name)
    business_unit = lower(var.context.business_unit)
    owner         = lower(replace(replace(var.context.owner, "@", "_"), ".", "_"))
    cost_center   = var.context.cost_center
    created_by    = lower(replace(replace(var.metadata.created_by, "@", "_"), ".", "_"))
    managed_by    = lower(var.metadata.managed_by)
    repository    = lower(var.metadata.repository)
    support_team  = lower(var.metadata.support_team)
    compliance    = lower(var.metadata.compliance)
  }
}

module "network" {
  source = "../../modules/gcp/network"

  network_name  = "${local.name_prefix}-network-${var.context.environment}"
  subnet_name   = "${local.name_prefix}-subnet-${var.context.environment}"
  region        = var.context.region
  subnet_cidr   = var.subnet_cidr
  pods_cidr     = var.pods_cidr
  services_cidr = var.services_cidr
}

moved {
  from = module.gke
  to   = module.gke[0]
}

moved {
  from = module.gpu_nodepool
  to   = module.gpu_nodepool[0]
}

module "gke" {
  count  = var.deployment_mode == "gke" ? 1 : 0
  source = "../../modules/gcp/gke"

  cluster_name        = "${local.name_prefix}-cluster-${var.context.environment}"
  location            = local.gke_location
  release_channel     = var.context.environment == "dev" ? "STABLE" : null
  deletion_protection = var.gke_deletion_protection
  network             = module.network.network_name
  subnetwork          = module.network.subnet_name
  labels              = local.labels
  project_id          = var.context.project_id
  workload_identity   = var.workload_identity
}

resource "google_container_node_pool" "system_pool" {
  count = var.deployment_mode == "gke" ? 1 : 0

  name           = "${local.name_prefix}-system-nodepool-${var.context.environment}"
  cluster        = module.gke[0].cluster_name
  location       = local.gke_location
  node_locations = [var.context.zone]

  autoscaling {
    total_min_node_count = 1
    total_max_node_count = 3
    location_policy      = "ANY"
  }

  management {
    auto_repair  = true
    auto_upgrade = true
  }

  node_config {
    machine_type = "e2-standard-4"
    image_type   = "COS_CONTAINERD"
    disk_size_gb = 30
    disk_type    = "pd-standard"
    tags         = ["gke-node", "${var.context.project_id}-gke"]
    oauth_scopes = ["https://www.googleapis.com/auth/cloud-platform"]
    labels       = merge(local.labels, { role = "system" })

    metadata = {
      disable-legacy-endpoints = "true"
    }

    dynamic "workload_metadata_config" {
      for_each = var.workload_identity == null ? [] : [true]

      content {
        mode = "GKE_METADATA"
      }
    }
  }
}

resource "google_compute_firewall" "gke_node_iap_ssh" {
  count = var.deployment_mode == "gke" && var.enable_gke_node_iap_ssh ? 1 : 0

  name          = "${local.name_prefix}-node-iap-ssh-${var.context.environment}"
  network       = module.network.network_name
  description   = "Allow SSH to private GKE nodes through IAP."
  direction     = "INGRESS"
  source_ranges = ["35.235.240.0/20"]
  target_tags   = ["gke-node"]

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }
}

module "gpu_nodepool" {
  count  = var.deployment_mode == "gke" ? 1 : 0
  source = "../../modules/gcp/gpu-nodepool"

  cluster_name              = module.gke[0].cluster_name
  location                  = local.gke_location
  node_locations            = length(var.gpu_node_locations) > 0 ? var.gpu_node_locations : [var.context.zone]
  node_pool_name            = "${local.name_prefix}-gpu-nodepool-${var.context.environment}"
  autoscaling_enabled       = var.gpu_pool_autoscaling_enabled
  spot                      = var.gpu_pool_spot
  node_count                = var.gpu.node_count
  min_node_count            = var.min_gpu_node_count
  max_node_count            = var.gpu.node_count
  machine_type              = var.gpu.machine_type
  gpu_type                  = var.gpu.gpu_type
  gpu_count                 = var.gpu.gpu_count
  disk_size_gb              = var.gpu_disk_size_gb
  disk_type                 = var.gpu_disk_type
  node_tags                 = ["gke-node", "${var.context.project_id}-gke"]
  labels                    = local.labels
  workload_identity_enabled = var.workload_identity != null
}

resource "google_storage_bucket" "model_artifacts" {
  count = var.bucket_name == null ? 0 : 1

  name                        = var.bucket_name
  location                    = var.bucket_location == null ? var.context.region : var.bucket_location
  storage_class               = "STANDARD"
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  labels                      = local.labels
}

resource "google_storage_bucket_iam_member" "workload_identity_reader" {
  count = var.deployment_mode == "gke" && var.bucket_name != null && var.workload_identity != null ? 1 : 0

  bucket = google_storage_bucket.model_artifacts[0].name
  role   = "roles/storage.objectViewer"
  member = "serviceAccount:${module.gke[0].workload_identity_service_account_email}"
}