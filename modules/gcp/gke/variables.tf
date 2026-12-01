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