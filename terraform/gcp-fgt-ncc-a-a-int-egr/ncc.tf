resource "google_project_service" "network_connectivity" {
  project            = var.project
  service            = "networkconnectivity.googleapis.com"
  disable_on_destroy = false
}

resource "google_network_connectivity_hub" "star" {
  name            = "${var.prefix}-fgt-star-${random_string.string.result}"
  description     = "FortiGate Trust center and application edge spokes"
  project         = var.project
  policy_mode     = "PRESET"
  preset_topology = "STAR"

  depends_on = [google_project_service.network_connectivity]
}

resource "google_network_connectivity_spoke" "trust" {
  name        = "${var.prefix}-trust-spoke-${random_string.string.result}"
  description = "FortiGate Trust VPC center spoke"
  location    = "global"
  project     = var.project
  hub         = google_network_connectivity_hub.star.id
  group       = "${google_network_connectivity_hub.star.id}/groups/center"

  linked_vpc_network {
    uri = google_compute_network.compute_network["trust-vpc"].self_link
  }
}

resource "google_network_connectivity_spoke" "applications" {
  for_each = toset(["app1", "app2"])

  name        = "${var.prefix}-${each.key}-spoke-${random_string.string.result}"
  description = "${each.key} VPC edge spoke"
  location    = "global"
  project     = var.project
  hub         = google_network_connectivity_hub.star.id
  group       = "${google_network_connectivity_hub.star.id}/groups/edge"

  linked_vpc_network {
    uri = google_compute_network.compute_network["${each.key}-vpc"].self_link
  }
}
