variable "role_name_prefix" {
  type = string
}

variable "oidc_provider_arn" {
  type = string
}

variable "oidc_issuer_url" {
  type = string

  validation {
    condition     = startswith(var.oidc_issuer_url, "https://")
    error_message = "oidc_issuer_url must use the https:// scheme."
  }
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

variable "policy_arns" {
  type    = list(string)
  default = []
}
