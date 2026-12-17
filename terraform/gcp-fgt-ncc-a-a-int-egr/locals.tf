locals {

  prefix = var.prefix

  region = var.region
  zone   = var.zone
  zone2  = var.zone2

  fortigate_license_files = var.fortigate_license_files
  flex_tokens             = var.flex_tokens
  license_type            = var.license_type
  fgsp                    = var.fgsp

  #######################
  # Static IPs
  #######################

  compute_addresses = {
    "elb-static-ip" = {
      region       = local.region
      name         = "${local.prefix}-elb-static-ip-${random_string.string.result}"
      subnetwork   = null
      address      = null
      address_type = "EXTERNAL"
    }
    "fgt1-static-ip" = {
      region       = local.region
      name         = "${local.prefix}-fgt1-static-ip-${random_string.string.result}"
      subnetwork   = null
      address      = null
      address_type = "EXTERNAL"
    }
    "fgt2-static-ip" = {
      region       = local.region
      name         = "${local.prefix}-fgt2-static-ip-${random_string.string.result}"
      subnetwork   = null
      address      = null
      address_type = "EXTERNAL"
    }
    "ilb-ip" = {
      region       = local.region
      name         = "${local.prefix}-ilb-ip-${random_string.string.result}"
      subnetwork   = google_compute_subnetwork.compute_subnetwork["trust-subnet-1"].id
      address      = null
      address_type = "INTERNAL"
    }
    "fgt1-trust-ip" = {
      region       = local.region
      name         = "${local.prefix}-fgt1-trust-ip-${random_string.string.result}"
      subnetwork   = google_compute_subnetwork.compute_subnetwork["trust-subnet-1"].id
      address      = null
      address_type = "INTERNAL"
    }
    "fgt2-trust-ip" = {
      region       = local.region
      name         = "${local.prefix}-fgt2-trust-ip-${random_string.string.result}"
      subnetwork   = google_compute_subnetwork.compute_subnetwork["trust-subnet-1"].id
      address      = null
      address_type = "INTERNAL"
    }
    "fgt1-untrust-ip" = {
      region       = local.region
      name         = "${local.prefix}-fgt1-untrust-ip-${random_string.string.result}"
      subnetwork   = google_compute_subnetwork.compute_subnetwork["untrust-subnet-1"].id
      address      = null
      address_type = "INTERNAL"
    }
    "fgt2-untrust-ip" = {
      region       = local.region
      name         = "${local.prefix}-fgt2-untrust-ip-${random_string.string.result}"
      subnetwork   = google_compute_subnetwork.compute_subnetwork["untrust-subnet-1"].id
      address      = null
      address_type = "INTERNAL"
    }
  }

  #######################
  # Compute Networks
  #######################

  compute_networks = {
    "untrust-vpc" = {
      region                  = local.region
      name                    = "${local.prefix}-untrust-vpc-${random_string.string.result}"
      auto_create_subnetworks = false
      routing_mode            = "REGIONAL"
    }
    "trust-vpc" = {
      region                  = local.region
      name                    = "${local.prefix}-trust-vpc-${random_string.string.result}"
      auto_create_subnetworks = false
      routing_mode            = "REGIONAL"
    }
    "app1-vpc" = {
      region                  = local.region
      name                    = "${local.prefix}-app1-vpc-${random_string.string.result}"
      auto_create_subnetworks = false
      routing_mode            = "REGIONAL"
    }
    "app2-vpc" = {
      region                  = local.region
      name                    = "${local.prefix}-app2-vpc-${random_string.string.result}"
      auto_create_subnetworks = false
      routing_mode            = "REGIONAL"
    }
  }
  #######################
  # Compute Subnets
  #######################

  compute_subnetworks = {
    "untrust-subnet-1" = {
      region        = local.region
      network       = google_compute_network.compute_network["untrust-vpc"].id
      name          = "${local.prefix}-untrust-subnet-${random_string.string.result}"
      ip_cidr_range = "10.15.0.0/24"
    }
    "trust-subnet-1" = {
      region        = local.region
      network       = google_compute_network.compute_network["trust-vpc"].id
      name          = "${local.prefix}-trust-subnet-${random_string.string.result}"
      ip_cidr_range = "10.15.1.0/24"
    }
    "app1-subnet-1" = {
      region        = local.region
      network       = google_compute_network.compute_network["app1-vpc"].id
      name          = "${local.prefix}-app1-subnet-${random_string.string.result}"
      ip_cidr_range = var.application_subnet_cidrs.app1
    }
    "app2-subnet-1" = {
      region        = local.region
      network       = google_compute_network.compute_network["app2-vpc"].id
      name          = "${local.prefix}-app2-subnet-${random_string.string.result}"
      ip_cidr_range = var.application_subnet_cidrs.app2
    }
  }

  #######################
  # Compute Firewalls
  #######################

  compute_firewalls = {
    "untrust-vpc-ingress" = {
      name               = format("%s-ingress", google_compute_network.compute_network["untrust-vpc"].name)
      network            = google_compute_network.compute_network["untrust-vpc"].name
      direction          = "INGRESS"
      source_ranges      = ["0.0.0.0/0"]
      destination_ranges = null
      allow = [{
        protocol = "all"
      }]
    }
    "trust-vpc-ingress" = {
      name               = format("%s-ingress", google_compute_network.compute_network["trust-vpc"].name)
      network            = google_compute_network.compute_network["trust-vpc"].name
      direction          = "INGRESS"
      source_ranges      = ["0.0.0.0/0"]
      destination_ranges = null
      allow = [{
        protocol = "all"
      }]
    }
  }

  #######################
  # Template Files
  #######################

  template_files = {
    "fgt1-template" = {
      fgt_name         = "fgt1"
      template_file    = "fgt.conf"
      admin_port       = var.admin_port
      fgt_password     = var.fgt_password
      healthcheck_port = var.healthcheck_port
      license_type     = var.license_type
      license_token    = local.flex_tokens[0] != "" ? local.flex_tokens[0] : null
      license_file     = local.fortigate_license_files["fgt1_instance"].name != null ? file(local.fortigate_license_files["fgt1_instance"].name) : null
      port1-ip         = google_compute_address.compute_address["fgt1-untrust-ip"].address
      port2-ip         = google_compute_address.compute_address["fgt1-trust-ip"].address
      elb_ip           = google_compute_address.compute_address["elb-static-ip"].address
      ilb_ip           = google_compute_address.compute_address["ilb-ip"].address
      ext_gw           = google_compute_subnetwork.compute_subnetwork["untrust-subnet-1"].gateway_address
      int_gw           = google_compute_subnetwork.compute_subnetwork["trust-subnet-1"].gateway_address
      int_cidr         = google_compute_subnetwork.compute_subnetwork["trust-subnet-1"].ip_cidr_range
      app1_cidr        = var.application_subnet_cidrs.app1
      app2_cidr        = var.application_subnet_cidrs.app2
      fgsp             = local.fgsp
      ha_index         = "1"
      peerip           = google_compute_address.compute_address["fgt2-trust-ip"].address
    }
    "fgt2-template" = {
      fgt_name         = "fgt2"
      template_file    = "fgt.conf"
      admin_port       = var.admin_port
      fgt_password     = var.fgt_password
      healthcheck_port = var.healthcheck_port
      license_type     = var.license_type
      license_token    = local.flex_tokens[1] != "" ? local.flex_tokens[1] : null
      license_file     = local.fortigate_license_files["fgt2_instance"].name != null ? file(local.fortigate_license_files["fgt2_instance"].name) : null
      port1-ip         = google_compute_address.compute_address["fgt2-untrust-ip"].address
      port2-ip         = google_compute_address.compute_address["fgt2-trust-ip"].address
      elb_ip           = google_compute_address.compute_address["elb-static-ip"].address
      ilb_ip           = google_compute_address.compute_address["ilb-ip"].address
      ext_gw           = google_compute_subnetwork.compute_subnetwork["untrust-subnet-1"].gateway_address
      int_gw           = google_compute_subnetwork.compute_subnetwork["trust-subnet-1"].gateway_address
      int_cidr         = google_compute_subnetwork.compute_subnetwork["trust-subnet-1"].ip_cidr_range
      app1_cidr        = var.application_subnet_cidrs.app1
      app2_cidr        = var.application_subnet_cidrs.app2
      fgsp             = local.fgsp
      ha_index         = "2"
      peerip           = google_compute_address.compute_address["fgt1-trust-ip"].address
    }
  }

  #######################
  # load balancers info
  #######################

  # back end sets
  ibess = {
    "ilb_bes1" = {
      name    = "${local.prefix}-ilb-bes1-${random_string.string.result}"
      region  = local.region
      network = google_compute_network.compute_network["trust-vpc"].self_link
      group1  = module.fortigates.instance_groups["fgt1_instance"].self_link
      group2  = module.fortigates.instance_groups["fgt2_instance"].self_link
    }
  }
  ebess = {
    "elb_bes1" = {
      name                  = "${local.prefix}-elb-bes1-${random_string.string.result}"
      region                = local.region
      load_balancing_scheme = "EXTERNAL"
      group1                = module.fortigates.instance_groups["fgt1_instance"].self_link
      group2                = module.fortigates.instance_groups["fgt2_instance"].self_link
    }
  }

  # forwarding rules

  ifwd_rules = {
    "ilb_fwd_1" = {
      name                  = "${local.prefix}-ilb-fwd-1-${random_string.string.result}"
      region                = local.region
      network               = google_compute_network.compute_network["trust-vpc"].self_link
      subnetwork            = google_compute_subnetwork.compute_subnetwork["trust-subnet-1"].name
      ip_address            = google_compute_address.compute_address["ilb-ip"].address
      all_ports             = true
      load_balancing_scheme = "INTERNAL"
      backend_service       = google_compute_region_backend_service.ibes["ilb_bes1"].self_link
      allow_global_access   = true
    }
  }
  efwd_rules = {
    "elb_fwd_1" = {
      name                  = "${local.prefix}-elb-fwd-1-${random_string.string.result}"
      region                = local.region
      network               = null
      subnetwork            = null
      ip_address            = google_compute_address.compute_address["elb-static-ip"].address
      all_ports             = true
      load_balancing_scheme = "EXTERNAL"
      backend_service       = google_compute_region_backend_service.ebes["elb_bes1"].self_link
    }

  }
}
