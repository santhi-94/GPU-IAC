variable "cluster_name" {
  type = string
}

variable "location" {
  type = string
}

variable "release_channel" {
  type    = string
  default = null
}

variable "deletion_protection" {
  type = bool
}

variable "network" {
  type = string
}

variable "subnetwork" {
  type = string
}

variable "labels" {
  type    = map(string)
  default = {}
}

variable "project_id" {
  type = string
}

variable "workload_identity" {
  type = object({
    service_account_id         = string
    namespaces                 = list(string)
    kubernetes_service_account = string
  })
  default = null
}