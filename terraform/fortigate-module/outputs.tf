output "image" {
  description = "Image path used for the FortiGate boot disks."
  value       = local.image
}

output "instances" {
  description = "VM identifiers and network addresses, keyed like var.instances."
  value = {
    for key, vm in google_compute_instance.fortigate : key => {
      id           = vm.id
      name         = vm.name
      self_link    = vm.self_link
      zone         = vm.zone
      internal_ips = [for nic in vm.network_interface : nic.network_ip]
      external_ips = [for nic in vm.network_interface : length(nic.access_config) > 0 ? nic.access_config[0].nat_ip : null]
    }
  }
}

output "instance_groups" {
  description = "Optional unmanaged instance groups, keyed like var.instances."
  value = {
    for key, group in google_compute_instance_group.fortigate : key => {
      id        = group.id
      name      = group.name
      self_link = group.self_link
      zone      = group.zone
    }
  }
}

output "log_disks" {
  description = "Optional log disks, keyed like var.instances."
  value = {
    for key, disk in google_compute_disk.log : key => {
      id        = disk.id
      name      = disk.name
      self_link = disk.self_link
    }
  }
}
