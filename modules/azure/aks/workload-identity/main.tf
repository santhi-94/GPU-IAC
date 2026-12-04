locals {
  namespaces = toset([
    for namespace in var.namespaces : trimspace(namespace)
    if trimspace(namespace) != ""
  ])
}

resource "azurerm_user_assigned_identity" "workload" {
  name                = var.identity_name
  location            = var.location
  resource_group_name = var.resource_group_name
}

resource "azurerm_federated_identity_credential" "workload" {
  for_each = local.namespaces

  name                = "${var.identity_name}-${each.key}"
  resource_group_name = var.resource_group_name
  parent_id           = azurerm_user_assigned_identity.workload.id
  audience            = ["api://AzureADTokenExchange"]
  issuer              = var.oidc_issuer_url
  subject             = "system:serviceaccount:${each.key}:${var.kubernetes_service_account}"
}

resource "azurerm_role_assignment" "workload" {
  scope                = var.role_assignment_scope
  role_definition_name = var.role_definition_name
  principal_id         = azurerm_user_assigned_identity.workload.principal_id
  principal_type       = "ServicePrincipal"
}
