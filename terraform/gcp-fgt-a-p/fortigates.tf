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

  fortigate_vm_image     = var.fortigate_vm_image
  fortigate_version      = var.fortigate_version
  fortigate_license_type = local.fortigate_image_license_type

  instances = {
    for key, node in local.fortigate_nodes : key => {
      name         = "${var.prefix}-fgt${node.number}-${random_string.string.result}"
      zone         = node.zone
      machine_type = var.fortigate_machine_type
      tags         = ["fgt"]
      user_data    = local.rendered_templates["fgt${node.number}-template"]
      metadata = {
        enable-oslogin = "TRUE"
      }

      log_disk = {
        name = "fgt${node.number}-logdisk-${random_string.string.result}"
        size = 30
      }

      instance_group = {
        name = "${var.prefix}-fgt${node.number}-umig-${random_string.string.result}"
      }

      network_interfaces = [
        {
          network    = google_compute_network.vpc_networks["untrust_vpc"].id
          subnetwork = google_compute_subnetwork.compute_subnetwork["untrust-subnet-1"].name
          network_ip = google_compute_address.compute_address["fgt${node.number}-untrust-ip"].address
        },
        {
          network         = google_compute_network.vpc_networks["trust_vpc"].id
          subnetwork      = google_compute_subnetwork.compute_subnetwork["trust-subnet-1"].name
          network_ip      = google_compute_address.compute_address["fgt${node.number}-trust-ip"].address
          alias_ip_ranges = lookup(var.trust_alias_ip_ranges, "fgt${node.number}", [])
        },
        {
          network    = google_compute_network.vpc_networks["ha_vpc"].id
          subnetwork = google_compute_subnetwork.compute_subnetwork["ha-subnet-1"].name
          network_ip = google_compute_address.compute_address["fgt${node.number}-ha-ip"].address
        },
        {
          network    = google_compute_network.vpc_networks["mgmt_vpc"].id
          subnetwork = google_compute_subnetwork.compute_subnetwork["mgmt-subnet-1"].name
          network_ip = google_compute_address.compute_address["fgt${node.number}-mgmt-ip"].address
          access_config = {
            nat_ip = google_compute_address.compute_address["fgt${node.number}-static-ip"].address
          }
        }
      ]
    }
  }

  depends_on = [
    google_compute_router_nat.compute_router_nat,
    google_compute_firewall.compute_firewall,
    google_compute_route.default_route,
    google_compute_address.compute_address
  ]
}
