resource "google_container_cluster" "gke" {
  name     = var.cluster_name
  location = var.location

  deletion_protection = var.deletion_protection
  resource_labels     = var.labels

  lifecycle {
    prevent_destroy = false
  }

  dynamic "release_channel" {
    for_each = var.release_channel == null ? [] : [var.release_channel]

    content {
      channel = release_channel.value
    }
  }

  dynamic "workload_identity_config" {
    for_each = var.workload_identity == null ? [] : [true]

    content {
      workload_pool = "${var.project_id}.svc.id.goog"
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

resource "google_service_account" "workload_identity" {
  count = var.workload_identity == null ? 0 : 1

  account_id = var.workload_identity.service_account_id
}

resource "google_service_account_iam_member" "workload_identity" {
  for_each = var.workload_identity == null ? toset([]) : toset([
    for namespace in var.workload_identity.namespaces : trimspace(namespace)
    if trimspace(namespace) != ""
  ])

  service_account_id = google_service_account.workload_identity[0].name
  role               = "roles/iam.workloadIdentityUser"
  member             = "serviceAccount:${var.project_id}.svc.id.goog[${each.key}/${var.workload_identity.kubernetes_service_account}]"

  depends_on = [google_container_cluster.gke]
}