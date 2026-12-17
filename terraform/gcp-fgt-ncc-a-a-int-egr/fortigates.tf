locals {
  fortigate_nodes = {
    fgt1_instance = {
      number = 1
      zone   = var.zone
    }
    fgt2_instance = {
      number = 2
      zone   = var.zone2
    }
  }
}

module "fortigates" {
  source = "../fortigate-module"

  fortigate_vm_image     = var.fortigate_vm_image == "" ? null : var.fortigate_vm_image
  fortigate_version      = var.fortigate_version
  fortigate_license_type = var.fortigate_license_type

  instances = {
    for key, node in local.fortigate_nodes : key => {
      name         = "${var.prefix}-fgt${node.number}-${random_string.string.result}"
      zone         = node.zone
      machine_type = var.fortigate_machine_type
      tags         = ["fgt"]
      user_data    = local.rendered_templates["fgt${node.number}-template"]

      log_disk = {
        name = "fgt${node.number}-logdisk-${random_string.string.result}"
        size = 30
      }

      instance_group = {
        name = "${var.prefix}-fgt${node.number}-umig-${random_string.string.result}"
      }

      network_interfaces = [
        {
          network    = google_compute_network.compute_network["untrust-vpc"].name
          subnetwork = google_compute_subnetwork.compute_subnetwork["untrust-subnet-1"].name
          network_ip = google_compute_address.compute_address["fgt${node.number}-untrust-ip"].address
          access_config = {
            nat_ip = google_compute_address.compute_address["fgt${node.number}-static-ip"].address
          }
        },
        {
          network    = google_compute_network.compute_network["trust-vpc"].name
          subnetwork = google_compute_subnetwork.compute_subnetwork["trust-subnet-1"].name
          network_ip = google_compute_address.compute_address["fgt${node.number}-trust-ip"].address
        }
      ]
    }
  }
}
