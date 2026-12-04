output "cluster_name" {
  value = google_container_cluster.gke.name
}

output "workload_identity_service_account_email" {
  value = var.workload_identity == null ? null : google_service_account.workload_identity[0].email
}