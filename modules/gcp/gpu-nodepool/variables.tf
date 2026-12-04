variable "cluster_name" {
  type = string
}

variable "location" {
  type = string
}

variable "node_locations" {
  type = list(string)
}

variable "node_pool_name" {
  type = string
}

variable "autoscaling_enabled" {
  type = bool
}

variable "spot" {
  type = bool
}

variable "node_count" {
  type = number

  validation {
    condition     = var.node_count >= 0
    error_message = "node_count must be zero or greater."
  }
}

variable "min_node_count" {
  type = number

  validation {
    condition     = var.min_node_count >= 0
    error_message = "min_node_count must be zero or greater."
  }
}

variable "max_node_count" {
  type = number

  validation {
    condition     = var.max_node_count >= 1
    error_message = "max_node_count must be at least 1."
  }
}

variable "machine_type" {
  type = string
}

variable "gpu_type" {
  type = string
}

variable "gpu_count" {
  type = number

  validation {
    condition     = var.gpu_count >= 1
    error_message = "gpu_count must be at least 1."
  }
}

variable "node_tags" {
  type = list(string)
}

variable "labels" {
  type    = map(string)
  default = {}
}

variable "disk_size_gb" {
  type = number
}

variable "disk_type" {
  type = string
}

variable "workload_identity_enabled" {
  type    = bool
  default = false
}