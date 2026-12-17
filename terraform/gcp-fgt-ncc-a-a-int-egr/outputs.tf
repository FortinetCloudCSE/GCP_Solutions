# FGT-IP
output "fgt1_ip" {
  value = format("https://%s:8443", google_compute_address.compute_address["fgt1-static-ip"].address)
}

output "fgt2_ip" {
  value = format("https://%s:8443", google_compute_address.compute_address["fgt2-static-ip"].address)
}


# FGT-Username
output "fgt_username" {
  value = var.fgt_username
}

# FGT-Password
output "fgt_password" {
  value     = var.fgt_password
  sensitive = true
}

output "elb_addresses" {
  value = google_compute_address.compute_address["elb-static-ip"].address
}

output "ilb_address" {
  description = "FortiGate Trust ILB IP used by the application default routes."
  value       = google_compute_address.compute_address["ilb-ip"].address
}

output "ncc_hub" {
  value = google_network_connectivity_hub.star.id
}

output "ncc_spokes" {
  value = {
    trust = google_network_connectivity_spoke.trust.id
    app1  = google_network_connectivity_spoke.applications["app1"].id
    app2  = google_network_connectivity_spoke.applications["app2"].id
  }
}

output "application_vpcs" {
  value = {
    for app in ["app1", "app2"] : app => {
      network = google_compute_network.compute_network["${app}-vpc"].self_link
      subnet  = google_compute_subnetwork.compute_subnetwork["${app}-subnet-1"].self_link
      cidr    = google_compute_subnetwork.compute_subnetwork["${app}-subnet-1"].ip_cidr_range
    }
  }
}

output "application_vms" {
  description = "Private application VM names, zones, and internal IPs for browser SSH and testing."
  value = {
    for app, vm in google_compute_instance.application : app => {
      name        = vm.name
      zone        = vm.zone
      internal_ip = vm.network_interface[0].network_ip
    }
  }
}
