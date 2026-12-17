# The beta provider accepts an ILB IP in a connected VPC as the next hop.
# Create these after NCC has connected the Trust and application VPCs.
resource "google_compute_route" "application_default_via_fortigate" {
  provider = google-beta
  for_each = toset(["app1", "app2"])

  name         = "${var.prefix}-${each.key}-default-via-fgt-${random_string.string.result}"
  dest_range   = "0.0.0.0/0"
  network      = google_compute_network.compute_network["${each.key}-vpc"].self_link
  next_hop_ilb = google_compute_address.compute_address["ilb-ip"].address
  priority     = 100

  depends_on = [
    google_compute_forwarding_rule.ifwd_rule,
    google_network_connectivity_spoke.trust,
    google_network_connectivity_spoke.applications,
  ]

  lifecycle {
    replace_triggered_by = [google_compute_forwarding_rule.ifwd_rule["ilb_fwd_1"]]
  }
}
