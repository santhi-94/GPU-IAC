output "client_id" {
  description = "Client ID to set in the Kubernetes service account azure.workload.identity/client-id annotation."
  value       = azurerm_user_assigned_identity.workload.client_id
}

output "principal_id" {
  description = "Principal ID of the managed identity."
  value       = azurerm_user_assigned_identity.workload.principal_id
}

output "federated_identity_credential_ids" {
  description = "Federated identity credential IDs indexed by Kubernetes namespace."
  value       = { for namespace, credential in azurerm_federated_identity_credential.workload : namespace => credential.id }
}
