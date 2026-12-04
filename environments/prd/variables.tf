variable "context" {
  type = object({
    project_id    = string
    environment   = string
    region        = string
    zone          = string
    application   = string
    team_name     = string
    business_unit = string
    owner         = string
    cost_center   = string
  })
}

variable "metadata" {
  type = object({
    created_by   = string
    managed_by   = string
    repository   = string
    support_team = string
    compliance   = string
  })
}

variable "gpu" {
  type = object({
    node_count   = number
    machine_type = string
    gpu_type     = string
    gpu_count    = number
  })
}

variable "subnet_cidr" {
  type = string
}

variable "pods_cidr" {
  type = string
}

variable "services_cidr" {
  type = string
}

variable "bucket_name" {
  type    = string
  default = null
}

variable "bucket_location" {
  type    = string
  default = null
}

variable "gke_deletion_protection" {
  type    = bool
  default = false
}

variable "workload_identity" {
  type = object({
    service_account_id         = string
    namespaces                 = list(string)
    kubernetes_service_account = string
  })
  default = null

  validation {
    condition = var.workload_identity == null ? true : (
      length(var.workload_identity.namespaces) > 0 &&
      alltrue([for namespace in var.workload_identity.namespaces : trimspace(namespace) != ""])
    )
    error_message = "workload_identity.namespaces must contain at least one non-empty namespace."
  }
}
