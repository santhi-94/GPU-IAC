resource "google_container_cluster" "gke" {
  name     = var.cluster_name
  location = var.location

  deletion_protection = false
  resource_labels     = var.labels

  lifecycle {
    prevent_destroy = true
  }

  dynamic "release_channel" {
    for_each = var.release_channel == null ? [] : [var.release_channel]

    content {
      channel = release_channel.value
    }
  }

  network    = var.network
  subnetwork = var.subnetwork

  remove_default_node_pool = true
  initial_node_count       = 1

  private_cluster_config {
    enable_private_nodes    = true
    enable_private_endpoint = false
    master_ipv4_cidr_block  = "172.16.0.0/28"
  }

  ip_allocation_policy {
    cluster_secondary_range_name  = "pods"
    services_secondary_range_name = "services"
  }
}