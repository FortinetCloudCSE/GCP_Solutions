variable "fortigate_vm_image" {
  description = "Full image path. When set, overrides fortigate_version and fortigate_license_type."
  type        = string
  default     = null

  validation {
    condition     = var.fortigate_vm_image == null || length(trimspace(var.fortigate_vm_image)) > 0
    error_message = "fortigate_vm_image must be a nonempty image path when set."
  }
}

variable "fortigate_version" {
  description = "Two or three digit FortiOS image family version, or latest for the newest published image."
  type        = string
  default     = "76"

  validation {
    condition     = var.fortigate_version == "latest" || can(regex("^[0-9]{2,3}$", var.fortigate_version))
    error_message = "fortigate_version must be latest or a two or three digit version such as 76."
  }
}

variable "fortigate_license_type" {
  description = "Image licensing: byol for BYOL or FortiFlex, payg for on demand. FortiOS bootstrap licensing is supplied in user_data."
  type        = string
  default     = "byol"

  validation {
    condition     = contains(["byol", "payg"], var.fortigate_license_type)
    error_message = "fortigate_license_type must be byol or payg."
  }
}

variable "instances" {
  description = "FortiGate VMs keyed by a stable caller chosen name. Network interfaces are ordered as FortiOS ports. Supply a rendered FortiOS config as user_data."
  type = map(object({
    name         = string
    zone         = string
    machine_type = string
    network_interfaces = list(object({
      network    = string
      subnetwork = string
      network_ip = optional(string)
      stack_type = optional(string)
      access_config = optional(object({
        nat_ip       = optional(string)
        network_tier = optional(string)
      }))
      alias_ip_ranges = optional(list(object({
        ip_cidr_range         = string
        subnetwork_range_name = optional(string)
      })), [])
    }))
    user_data                 = optional(string)
    metadata                  = optional(map(string), {})
    tags                      = optional(list(string), [])
    can_ip_forward            = optional(bool, true)
    service_account_email     = optional(string)
    service_account_scopes    = optional(list(string), ["cloud-platform"])
    allow_stopping_for_update = optional(bool, true)
    boot_disk = optional(object({
      size        = optional(number)
      type        = optional(string)
      device_name = optional(string)
      auto_delete = optional(bool, true)
    }), {})
    log_disk = optional(object({
      name = string
      size = optional(number, 30)
      type = optional(string)
    }))
    instance_group = optional(object({
      name        = string
      description = optional(string)
      named_ports = optional(list(object({
        name = string
        port = number
      })), [])
    }))
  }))

  validation {
    condition     = length(var.instances) > 0 && alltrue([for vm in values(var.instances) : length(vm.network_interfaces) > 0 && length(vm.network_interfaces) <= 8])
    error_message = "Supply at least one instance, with one to eight ordered network interfaces per instance."
  }

  validation {
    condition     = alltrue([for vm in values(var.instances) : length(trimspace(vm.name)) > 0 && length(trimspace(vm.zone)) > 0 && length(trimspace(vm.machine_type)) > 0])
    error_message = "Each instance needs a nonempty name, zone, and machine_type."
  }

  validation {
    condition     = alltrue([for vm in values(var.instances) : vm.user_data == null || !contains(keys(vm.metadata), "user-data")])
    error_message = "Set user-data through either user_data or metadata, not both."
  }
}
