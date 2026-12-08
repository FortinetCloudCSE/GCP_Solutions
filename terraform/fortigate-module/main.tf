locals {
  image_license_prefix = var.fortigate_license_type == "payg" ? "fortinet-fgtondemand" : "fortinet-fgt"
  image                = var.fortigate_vm_image != null ? var.fortigate_vm_image : data.google_compute_image.fortigate[0].self_link
  log_disks            = { for key, vm in var.instances : key => vm if vm.log_disk != null }
  instance_groups      = { for key, vm in var.instances : key => vm if vm.instance_group != null }
  # C3D, C4, and C4A use Hyperdisk; N1, N2, and N2D use Persistent Disk.
  default_disk_types = {
    for key, vm in var.instances : key =>
    contains(["c3d", "c4", "c4a"], split("-", vm.machine_type)[0]) ? "hyperdisk-balanced" : "pd-standard"
  }
}

data "google_compute_image" "fortigate" {
  count = var.fortigate_vm_image == null ? 1 : 0

  project     = "fortigcp-project-001"
  family      = var.fortigate_version == "latest" ? null : "fortigate-${var.fortigate_version}-${var.fortigate_license_type}"
  filter      = var.fortigate_version == "latest" ? "name eq ^${local.image_license_prefix}-[0-9]+-[0-9]+-[0-9]+-w-license$" : null
  most_recent = var.fortigate_version == "latest"
}

resource "google_compute_disk" "log" {
  for_each = local.log_disks

  name = each.value.log_disk.name
  zone = each.value.zone
  size = each.value.log_disk.size
  type = coalesce(each.value.log_disk.type, local.default_disk_types[each.key])
}

resource "google_compute_instance" "fortigate" {
  for_each = var.instances

  name                      = each.value.name
  zone                      = each.value.zone
  machine_type              = each.value.machine_type
  can_ip_forward            = each.value.can_ip_forward
  tags                      = each.value.tags
  allow_stopping_for_update = each.value.allow_stopping_for_update
  metadata                  = each.value.user_data == null ? each.value.metadata : merge(each.value.metadata, { "user-data" = each.value.user_data })

  boot_disk {
    auto_delete = each.value.boot_disk.auto_delete
    device_name = each.value.boot_disk.device_name

    initialize_params {
      image = local.image
      size  = each.value.boot_disk.size
      type  = coalesce(each.value.boot_disk.type, local.default_disk_types[each.key])
    }
  }

  dynamic "attached_disk" {
    for_each = each.value.log_disk == null ? [] : [each.value.log_disk]
    content {
      source      = google_compute_disk.log[each.key].self_link
      device_name = attached_disk.value.name
      mode        = "READ_WRITE"
    }
  }

  dynamic "network_interface" {
    for_each = each.value.network_interfaces
    content {
      network    = network_interface.value.network
      subnetwork = network_interface.value.subnetwork
      network_ip = network_interface.value.network_ip
      stack_type = network_interface.value.stack_type

      dynamic "access_config" {
        for_each = network_interface.value.access_config == null ? [] : [network_interface.value.access_config]
        content {
          nat_ip       = access_config.value.nat_ip
          network_tier = access_config.value.network_tier
        }
      }

      dynamic "alias_ip_range" {
        for_each = network_interface.value.alias_ip_ranges
        content {
          ip_cidr_range         = alias_ip_range.value.ip_cidr_range
          subnetwork_range_name = alias_ip_range.value.subnetwork_range_name
        }
      }
    }
  }

  service_account {
    email  = each.value.service_account_email
    scopes = each.value.service_account_scopes
  }
}

resource "google_compute_instance_group" "fortigate" {
  for_each = local.instance_groups

  name        = each.value.instance_group.name
  description = each.value.instance_group.description
  zone        = each.value.zone
  instances   = [google_compute_instance.fortigate[each.key].self_link]

  dynamic "named_port" {
    for_each = each.value.instance_group.named_ports
    content {
      name = named_port.value.name
      port = named_port.value.port
    }
  }
}
