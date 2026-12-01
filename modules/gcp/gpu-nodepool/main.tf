resource "google_container_node_pool" "gpu_pool" {
  name               = var.node_pool_name
  cluster            = var.cluster_name
  location           = var.location
  node_locations     = var.node_locations
  node_count         = var.autoscaling_enabled ? null : var.node_count
  initial_node_count = var.autoscaling_enabled ? 0 : null

  dynamic "autoscaling" {
    for_each = var.autoscaling_enabled ? [true] : []

    content {
      total_min_node_count = var.min_node_count
      total_max_node_count = var.max_node_count
      location_policy      = "ANY"
    }
  }

  management {
    auto_repair  = true
    auto_upgrade = true
  }

  upgrade_settings {
    strategy        = "SURGE"
    max_surge       = 0
    max_unavailable = 1
  }

  node_config {
    machine_type = var.machine_type
    spot         = var.spot
    image_type   = "COS_CONTAINERD"
    disk_size_gb = 30
    disk_type    = "pd-standard"
    tags         = var.node_tags
    metadata = {
      disable-legacy-endpoints = "true"
    }

    dynamic "guest_accelerator" {
      for_each = startswith(var.machine_type, "n1-") ? [1] : []

      content {
        type  = var.gpu_type
        count = var.gpu_count
        gpu_driver_installation_config {
          gpu_driver_version = "DEFAULT"
        }
      }
    }

    oauth_scopes = ["https://www.googleapis.com/auth/cloud-platform"]
    labels       = merge(var.labels, { accelerator = var.gpu_type })

    taint {
      key    = "nvidia.com/gpu"
      value  = "present"
      effect = "NO_SCHEDULE"
    }
  }
}