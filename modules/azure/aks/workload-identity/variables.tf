variable "identity_name" {
  type = string
}

variable "location" {
  type = string
}

variable "resource_group_name" {
  type = string
}

variable "oidc_issuer_url" {
  type = string
}

variable "namespaces" {
  type = list(string)

  validation {
    condition = length(var.namespaces) > 0 && alltrue([
      for namespace in var.namespaces : trimspace(namespace) != ""
    ])
    error_message = "namespaces must contain at least one non-empty namespace."
  }
}

variable "kubernetes_service_account" {
  type = string
}

variable "role_assignment_scope" {
  type        = string
  description = "Azure resource ID to which the managed identity role is assigned."
}

variable "role_definition_name" {
  type        = string
  description = "Azure RBAC role granted to the managed identity at role_assignment_scope."
}
