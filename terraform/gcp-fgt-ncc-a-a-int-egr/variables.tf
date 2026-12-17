variable "project" {}
variable "region" {}
variable "zone" {}
variable "zone2" {}

variable "prefix" {}

variable "application_subnet_cidrs" {
  description = "Nonoverlapping subnet ranges for the two application VPCs."
  type = object({
    app1 = string
    app2 = string
  })
  default = {
    app1 = "10.15.2.0/24"
    app2 = "10.15.3.0/24"
  }
}

# FortiGates
variable "fortigate_machine_type" {
  type        = string
  description = "Machine type for FortiGate instances. Supported families: n1-standard, n2-standard, n2d-standard, c3d-standard, c4-standard, c4a-standard"
  validation {
    condition     = can(regex("^(n1-standard|n2-standard|n2d-standard|c3d-standard|c4-standard|c4a-standard)-[0-9]+$", var.fortigate_machine_type))
    error_message = "Machine type must be from n1-standard, n2-standard, n2d-standard, c3d-standard, c4-standard, or c4a-standard families."
  }
}
variable "fortigate_license_type" {
  description = "FortiGate image license type (payg or byol). Use byol for FortiFlex licensing."
  type        = string
  default     = "byol"

  validation {
    condition     = contains(["payg", "byol"], var.fortigate_license_type)
    error_message = "fortigate_license_type must be either \"payg\" or \"byol\"."
  }
}

variable "fortigate_version" {
  description = "FortiOS major/minor version used to select the image family, for example \"74\" or \"76\". Ignored when fortigate_vm_image is set."
  type        = string
  default     = "76"

  validation {
    condition     = can(regex("^[0-9]{2}$", var.fortigate_version))
    error_message = "fortigate_version must be two digits, for example \"74\" or \"76\"."
  }
}

variable "fortigate_vm_image" {
  description = "Explicit FortiGate image path. Leave empty to use the latest image in the selected family."
  type        = string
  default     = ""
}

variable "fgt_username" {
  type        = string
  default     = ""
  description = "FortiGate Username"
}
variable "fgt_password" {
  type        = string
  default     = ""
  description = "FortiGate Password"
}
variable "admin_port" {}

# debug
variable "enable_output" {
  type        = bool
  default     = true
  description = "Debug"
}

variable "healthcheck_port" {
  type        = number
  default     = 8008
  description = "Port used for LB health checks"
}

variable "flex_tokens" {
  type        = list(string)
  default     = ["", ""]
  description = "List of FortiFlex tokens to be applied during bootstrapping"
}

variable "license_type" {
  type        = string
  default     = "flex"
  description = "License type: flex, payg or byol"
}

variable "fortigate_license_files" {}

variable "fgsp" {
  type        = string
  default     = "true"
  description = "Enable FGSP session synchronization between the two active FortiGates."
}
