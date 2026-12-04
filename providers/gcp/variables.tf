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

variable "gke_location" {
  type    = string
  default = null
}

variable "gke_deletion_protection" {
  type    = bool
  default = false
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

variable "workload_identity" {
  type = object({
    service_account_id         = string
    namespaces                 = list(string)
    kubernetes_service_account = string
  })
  default = null
}

variable "deployment_mode" {
  type    = string
  default = "gke"

  validation {
    condition     = contains(["gke", "compute_vm"], var.deployment_mode)
    error_message = "deployment_mode must be either \"gke\" or \"compute_vm\"."
  }
}

variable "enable_gpu_vm" {
  type    = bool
  default = false
}

variable "enable_gke_node_iap_ssh" {
  type    = bool
  default = false
}

variable "min_gpu_node_count" {
  type    = number
  default = 0

  validation {
    condition     = var.min_gpu_node_count >= 0
    error_message = "min_gpu_node_count must be zero or greater."
  }
}

variable "gpu_pool_autoscaling_enabled" {
  type    = bool
  default = true
}

variable "gpu_pool_spot" {
  type    = bool
  default = true
}

variable "gpu_node_locations" {
  type    = list(string)
  default = []
}

variable "gpu_disk_size_gb" {
  type    = number
  default = 30
}

variable "gpu_disk_type" {
  type    = string
  default = "pd-standard"
}