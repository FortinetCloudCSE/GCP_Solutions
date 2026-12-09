resource "random_string" "string" {
  length           = 3
  special          = true
  override_special = ""
  min_lower        = 3
}

resource "google_compute_address" "compute_address" {
  for_each = local.compute_addresses

  name         = each.value.name
  region       = each.value.region
  address_type = each.value.address_type
  subnetwork   = each.value.subnetwork
  address      = each.value.address
}


resource "google_compute_region_health_check" "health_check" {
  name               = "${var.prefix}-healthcheck-http${var.healthcheck_port}-${var.region}"
  region             = var.region
  timeout_sec        = 2
  check_interval_sec = 2

  http_health_check {
    port = var.healthcheck_port
  }
}


resource "google_compute_region_backend_service" "ibes" {
  for_each = local.ibess

  name     = each.value.name
  region   = each.value.region
  network  = each.value.network
  protocol = "UNSPECIFIED"

  backend {
    group          = each.value.group1
    balancing_mode = "CONNECTION"
  }
  backend {
    group          = each.value.group2
    balancing_mode = "CONNECTION"
  }

  health_checks = [google_compute_region_health_check.health_check.self_link]

}

resource "google_compute_region_backend_service" "ebes" {
  for_each = local.ebess

  name                  = each.value.name
  region                = each.value.region
  load_balancing_scheme = each.value.load_balancing_scheme
  protocol              = "UNSPECIFIED"

  backend {
    group          = each.value.group1
    balancing_mode = "CONNECTION"
  }
  backend {
    group          = each.value.group2
    balancing_mode = "CONNECTION"
  }

  health_checks = [google_compute_region_health_check.health_check.self_link]

}

resource "google_compute_forwarding_rule" "ifwd_rule" {
  for_each              = local.ifwd_rules
  name                  = each.value.name
  region                = each.value.region
  network               = each.value.network
  subnetwork            = each.value.subnetwork
  ip_address            = each.value.ip_address
  all_ports             = true
  load_balancing_scheme = each.value.load_balancing_scheme
  backend_service       = each.value.backend_service
  allow_global_access   = true
}

resource "google_compute_forwarding_rule" "efwd_rule" {
  for_each              = local.efwd_rules
  name                  = each.value.name
  region                = each.value.region
  network               = each.value.network
  subnetwork            = each.value.subnetwork
  ip_address            = each.value.ip_address
  all_ports             = true
  load_balancing_scheme = each.value.load_balancing_scheme
  ip_protocol           = "L3_DEFAULT"
  backend_service       = each.value.backend_service

}


#enable all traffic to ilb
resource "google_compute_route" "default_route" {
  name         = "${var.prefix}-rt-default-via-fgt-${random_string.string.result}"
  dest_range   = "0.0.0.0/0"
  network      = google_compute_network.vpc_networks["trust_vpc"].id
  next_hop_ilb = google_compute_address.compute_address["ilb-ip"].address
  priority     = 100
}

resource "google_compute_firewall" "compute_firewall" {
  for_each = local.compute_firewalls

  name               = each.value.name
  network            = each.value.network
  direction          = each.value.direction
  source_ranges      = each.value.source_ranges
  destination_ranges = each.value.destination_ranges

  dynamic "allow" {
    for_each = each.value.allow
    content {
      protocol = allow.value.protocol
    }
  }
}

resource "google_compute_router" "compute_router" {
  for_each = local.compute_routers

  name    = each.value.name
  region  = each.value.region
  network = each.value.network
}

resource "google_compute_router_nat" "compute_router_nat" {
  for_each = local.compute_router_nats

  name                               = each.value.name
  router                             = google_compute_router.compute_router[each.value.router].name
  region                             = each.value.region
  nat_ip_allocate_option             = each.value.nat_ip_allocate_option
  nat_ips                            = each.value.nat_ips
  source_subnetwork_ip_ranges_to_nat = each.value.source_subnetwork_ip_ranges_to_nat

  log_config {
    enable = each.value.log_config_enable
    filter = each.value.log_config_filter
  }
}