module "fortigates" {
  source = "../fortigate-module"

  fortigate_vm_image     = var.fortigate_vm_image == "" ? null : var.fortigate_vm_image
  fortigate_version      = var.fortigate_version
  fortigate_license_type = var.fortigate_license_type

  instances = {
    for zone, config in var.zones : zone => {
      name         = "${local.prefix}-fgt-nsi-${zone}"
      zone         = zone
      machine_type = var.fortigate_machine_type
      tags         = ["fortigate-nsi", "allow-health-check"]

      boot_disk = {
        size        = 50
        device_name = "${local.prefix}-fgt-boot-${zone}"
      }

      network_interfaces = [
        {
          network    = google_compute_network.vpc_networks["inspection"].id
          subnetwork = google_compute_subnetwork.subnets["inspection_central"].id
          stack_type = "IPV4_ONLY"
        },
        {
          network    = google_compute_network.vpc_networks["management"].id
          subnetwork = google_compute_subnetwork.subnets["management_central"].id
          stack_type = "IPV4_ONLY"
          access_config = {
            network_tier = "PREMIUM"
          }
        }
      ]

      service_account_scopes = ["cloud-platform"]
      can_ip_forward         = true

      metadata = merge(
        {
          enable-oslogin = "TRUE"
          user-data = templatefile("${path.module}/templates/fortigate-config.tpl", {
            admin_port        = config.admin_port != null ? config.admin_port : var.admin_port
            admin_pass        = config.admin_password != null ? config.admin_password : var.admin_password
            fmg_ip            = config.fmg_ip != null ? config.fmg_ip : var.fmg_ip
            fmg               = config.fmg != null ? config.fmg : var.fmg
            flx_tok           = config.flx_tok != null ? config.flx_tok : ""
            mgmt_gw           = google_compute_subnetwork.subnets["management_central"].gateway_address
            insp_gw           = google_compute_subnetwork.subnets["inspection_central"].gateway_address
            ilb_ip            = google_compute_address.ilb_ip.address
            health_check_port = var.health_check_port
            frontend_ips      = [for k, v in google_compute_address.ilb_frontend_ips : v.address]
          })
        },
        config.custom_metadata
      )

      instance_group = {
        name        = "${local.prefix}-fgt-nsi-uig-${zone}"
        description = "Unmanaged instance group for FortiGate NSI in ${zone}"
        named_ports = [{
          name = "geneve"
          port = 6081
        }]
      }
    }
  }
}
