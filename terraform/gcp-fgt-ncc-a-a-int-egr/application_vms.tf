locals {
  application_vms = {
    app1 = var.zone
    app2 = var.zone2
  }
}

resource "google_project_service" "iap" {
  project            = var.project
  service            = "iap.googleapis.com"
  disable_on_destroy = false
}

# Browser SSH to VMs without external IPs uses Identity-Aware Proxy.
resource "google_compute_firewall" "application_iap_ssh" {
  for_each = local.application_vms

  name          = "${var.prefix}-${each.key}-iap-ssh-${random_string.string.result}"
  network       = google_compute_network.compute_network["${each.key}-vpc"].self_link
  direction     = "INGRESS"
  source_ranges = ["35.235.240.0/20"]
  target_tags   = ["application-test"]

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  depends_on = [google_project_service.iap]
}

resource "google_compute_firewall" "application_test_traffic" {
  for_each = local.application_vms

  name          = "${var.prefix}-${each.key}-test-traffic-${random_string.string.result}"
  network       = google_compute_network.compute_network["${each.key}-vpc"].self_link
  direction     = "INGRESS"
  source_ranges = values(var.application_subnet_cidrs)
  target_tags   = ["application-test"]

  allow {
    protocol = "tcp"
    ports    = ["80", "5001"]
  }

  allow {
    protocol = "icmp"
  }
}

# Keep IAP tunnel replies on Google's gateway rather than sending them
# through the FortiGate default route and its source NAT policy.
resource "google_compute_route" "application_iap_return" {
  for_each = local.application_vms

  name             = "${var.prefix}-${each.key}-iap-return-${random_string.string.result}"
  dest_range       = "35.235.240.0/20"
  network          = google_compute_network.compute_network["${each.key}-vpc"].self_link
  next_hop_gateway = "default-internet-gateway"
  priority         = 50
}

resource "google_compute_instance" "application" {
  for_each = local.application_vms

  name         = "${var.prefix}-${each.key}-vm-${random_string.string.result}"
  zone         = each.value
  machine_type = "e2-micro"
  tags         = ["application-test"]

  boot_disk {
    initialize_params {
      image = "projects/ubuntu-os-cloud/global/images/family/ubuntu-2404-lts-amd64"
      size  = 10
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.compute_subnetwork["${each.key}-subnet-1"].self_link
    # No access_config: the VM has only an internal IP address.
  }

  metadata = {
    user-data = file("${path.module}/templates/application-cloud-init.yaml")
  }

  depends_on = [
    google_compute_route.application_default_via_fortigate,
    google_compute_route.application_iap_return,
    google_compute_firewall.application_iap_ssh,
    google_compute_firewall.application_test_traffic,
  ]
}
