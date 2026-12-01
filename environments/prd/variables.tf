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
