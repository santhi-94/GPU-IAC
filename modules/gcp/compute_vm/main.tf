resource "google_compute_firewall" "gpu_vm_iap_ssh" {
  count = var.deployment_mode == "compute_vm" && var.enable_gpu_vm ? 1 : 0

  name        = "${local.name_prefix}-gpu-vm-iap-ssh-${var.context.environment}"
  network     = module.network.network_name
  description = "Allow SSH to the private GPU test VM through IAP."
  direction   = "INGRESS"
  source_ranges = [
    "35.235.240.0/20",
  ]
  target_tags = ["gpu-test-vm"]

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }
}

resource "google_compute_instance" "gpu_vm" {
  count = var.deployment_mode == "compute_vm" && var.enable_gpu_vm ? 1 : 0

  name         = "${lower(var.context.team_name)}-${lower(var.context.business_unit)}-gpu-vm-${var.context.environment}"
  machine_type = var.gpu.machine_type
  zone         = var.context.zone
  tags         = ["gpu-test-vm"]
  labels       = local.labels

  boot_disk {
    initialize_params {
      image = "projects/ubuntu-os-cloud/global/images/family/ubuntu-2204-lts"
      size  = 50
      type  = "pd-balanced"
    }
  }

  network_interface {
    subnetwork = module.network.subnet_name
  }

  dynamic "guest_accelerator" {
    for_each = startswith(var.gpu.machine_type, "n1-") ? [var.gpu] : []

    content {
      type  = guest_accelerator.value.gpu_type
      count = guest_accelerator.value.gpu_count
    }
  }

  scheduling {
    on_host_maintenance = "TERMINATE"
    automatic_restart   = true
  }

  metadata_startup_script = <<-EOT
    #!/bin/bash
    set -euo pipefail

    installer_dir="/opt/google/cuda-installer"
    if test -f "$installer_dir/cuda_installation"; then
      exit 0
    fi

    mkdir -p "$installer_dir"
    cd "$installer_dir"
    apt-get update
    DEBIAN_FRONTEND=noninteractive apt-get install -y curl python3
    curl -fSsL -O https://storage.googleapis.com/compute-gpu-installation-us/installer/latest/cuda_installer.pyz
    python3 cuda_installer.pyz install_driver --installation-mode=repo --installation-branch=prod
    touch cuda_installation
  EOT
}
