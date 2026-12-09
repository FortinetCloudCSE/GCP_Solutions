# FortiGate VM module

This module creates FortiGate Compute Engine VMs from an existing set of VPCs and
subnets. Each VM can have one to eight ordered network interfaces, optional
external or alias IPs, an optional log disk, and an optional unmanaged instance
group. The caller owns its VPCs, subnets, reserved addresses, firewall rules,
Cloud NAT, routes, health checks, load balancers, and NSI resources. This keeps
those topology-specific resources in their templates.

Use the Google provider configured by the calling root module. The module
requires Terraform 1.3 or newer and Google provider 5.0 or newer. It makes no
project or region assumptions for the VMs: every VM has a zone, and the Google
provider supplies the project. Images are read from `fortigcp-project-001`.

## Example: two-interface FortiGate pair

This is the VM portion of `gcp-fgt-a_a`. Its existing template can render each
FortiOS configuration in the caller using `templatefile(...)` and pass the result
as `user_data`. Keep license files or FortiFlex tokens in that rendered config.

```hcl
module "fortigates" {
  source = "../fortigate-module"

  fortigate_version      = var.fortigate_version
  fortigate_license_type = var.fortigate_license_type
  fortigate_vm_image     = var.fortigate_vm_image == "" ? null : var.fortigate_vm_image

  instances = {
    fgt1 = {
      name         = "${var.prefix}-fgt1"
      zone         = var.zone
      machine_type = var.fortigate_machine_type
      user_data    = local.rendered_templates["fgt1-template"]
      tags         = ["fgt"]
      log_disk = {
        name = "${var.prefix}-fgt1-log"
      }
      instance_group = {
        name = "${var.prefix}-fgt1-umig"
      }
      network_interfaces = [
        {
          network    = google_compute_network.compute_network["untrust-vpc"].id
          subnetwork = google_compute_subnetwork.compute_subnetwork["untrust-subnet-1"].id
          network_ip = google_compute_address.compute_address["fgt1-untrust-ip"].address
          access_config = {
            nat_ip = google_compute_address.compute_address["fgt1-static-ip"].address
          }
        },
        {
          network    = google_compute_network.compute_network["trust-vpc"].id
          subnetwork = google_compute_subnetwork.compute_subnetwork["trust-subnet-1"].id
          network_ip = google_compute_address.compute_address["fgt1-trust-ip"].address
        }
      ]
    }
    # Add fgt2 with its own zone, addresses, startup config, log disk, and group.
  }
}

# Backend services can use module.fortigates.instance_groups["fgt1"].self_link.
# Management URLs can use module.fortigates.instances["fgt1"].external_ips[0].
```

The four-interface `gcp-fgt-a-p-new` template uses the same map shape with
untrust, trust, HA, and management entries in `network_interfaces`, in that
order. Put `alias_ip_ranges` on the trust entry and `access_config` on the
management entry. Its FGCP configuration remains in its own `fgt.tpl`.

## Example: one VM per NSI zone

The `gcp-fgt-nsi` template generates `instances` from its zones. Its NSI
resources and load balancer remain in the caller.

```hcl
module "fortigates" {
  source = "../fortigate-module"

  fortigate_version      = var.fortigate_version
  fortigate_license_type = var.fortigate_license_type
  fortigate_vm_image     = var.fortigate_vm_image == "" ? null : var.fortigate_vm_image

  instances = {
    for zone, config in var.zones : zone => {
      name         = "${var.prefix}-fgt-nsi-${zone}"
      zone         = zone
      machine_type = var.fortigate_machine_type
      tags         = ["fortigate-nsi", "allow-health-check"]
      boot_disk = {
        size = 50
      }
      user_data = templatefile("${path.module}/templates/fortigate-config.tpl", {
        admin_port        = var.admin_port
        admin_pass        = var.admin_password
        fmg_ip            = var.fmg_ip
        fmg               = var.fmg
        flx_tok           = config.flx_tok != null ? config.flx_tok : ""
        mgmt_gw           = google_compute_subnetwork.subnets["management_central"].gateway_address
        insp_gw           = google_compute_subnetwork.subnets["inspection_central"].gateway_address
        ilb_ip            = google_compute_address.ilb_ip.address
        health_check_port = var.health_check_port
        frontend_ips      = [for ip in google_compute_address.ilb_frontend_ips : ip.address]
      })
      metadata = {
        enable-oslogin = "TRUE"
      }
      instance_group = {
        name = "${var.prefix}-fgt-nsi-uig-${zone}"
        named_ports = [{
          name = "geneve"
          port = var.geneve_port
        }]
      }
      network_interfaces = [
        {
          network    = google_compute_network.vpc_networks["inspection"].id
          subnetwork = google_compute_subnetwork.subnets["inspection_central"].id
        },
        {
          network    = google_compute_network.vpc_networks["management"].id
          subnetwork = google_compute_subnetwork.subnets["management_central"].id
          access_config = {
            network_tier = "PREMIUM"
          }
        }
      ]
    }
  }
}
```

`access_config = {}` requests an ephemeral external IP. Omit
`access_config` for a private interface. The first network interface is
FortiOS `port1`, the second is `port2`, and so on. Set an interface's
`stack_type` when the caller requires an explicit IP stack mode.

The module supports `n1-standard-*`, `n2-standard-*`, `n2d-standard-*`,
`c3d-standard-*`, `c4-standard-*`, and `c4a-standard-*` machine types. It
defaults both boot and optional log disks to `pd-standard` for N1, N2, and
N2D, or `hyperdisk-balanced` for C3D, C4, and C4A. Set `boot_disk.type` or
`log_disk.type` to override these defaults. The selected machine type must
also be available in each VM's zone.

`fortigate_version` selects the latest image in its version and license
family. `"latest"` selects the newest published image for the chosen license
type. A full `fortigate_vm_image` overrides both settings. FortiFlex uses a
BYOL image. Image family lookup can select a newer image on a later plan;
pin a full image path when that is undesirable.

Startup configs often contain credentials or license tokens. Terraform stores
the rendered `user_data` in state, so protect the state backend and avoid
putting credentials in outputs.

## Adopting an existing deployment

Each template using this module includes `moved.tf` blocks for its former VM,
disk, and instance group state addresses. Inspect the plan for replacement and
configuration differences before applying an existing deployment.
