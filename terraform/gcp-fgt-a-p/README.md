# GCP Active/Passive dual zone FortiGate POC

This terraform will deploy a High Availability pair of FortiGate VMs with 4 interfaces in newly created VPC networks. Port1 will be in the "untrust" network, port 2 will be in the "trust" network, port 3 will serve as heartbeat, and port 4 will be management. Each interface is deployed in a separate VPC network for security segmentation. There are no Public IP's assigned to port1. This design uses a "Load Balancer Sandwich", with FortiGates in a back end set. The external load balancer has been assigned a public IP address. Port4 (management) on both FortiGates have been assigned public IP addresses. You will be able to manage the FortiGates with these.

> [!NOTE]
> FIPS cipher mode and loopback probe handling are optional. Both are disabled by default.

> **FIPS scope note.** With `enable_fips_ciphers = true`, the template sets `set status fips-ciphers`, which is FIPS cipher mode, not full
> FIPS-CC mode (`set status enable`). Cipher mode restricts IKE phase 1, SSH and TLS ciphers. It does
> **not** restrict IPsec **phase 2** proposals: the full list, including `null-md5`, `null-sha1`,
> `des-*` and `3des-*`, stays selectable. Pin phase 1 and phase 2 proposals explicitly on every
> tunnel. See the commented block in `templates/fgt.tpl`.
>
> Neither mode produces a CMVP certificate. `fips-ciphers` is a cipher policy; a validated module is a
> specific certified firmware build on a certified platform.

## How do you run these?

1. Log into GCP console and open a cloud shell.
1. Clone the parent repository with `git clone https://github.com/FortinetCloudCSE/GCP_Solutions.git`, then work in `GCP_Solutions/terraform/gcp-fgt-a-p`. This template loads the sibling `../fortigate-module` directory.
1. Copy `terraform.tfvars.example` to `terraform.tfvars` and update the variables for your deployment:
   - `project` - Your GCP project ID
   - `region` - GCP region (e.g., "us-central1")
   - `zone` - Primary availability zone (e.g., "us-central1-a")
   - `zone2` - Secondary availability zone (e.g., "us-central1-b")
   - `prefix` - A unique prefix for your resources
   - `fortigate_version` - `latest` (default), or a FortiOS image family such as `76` or `80`
   - `fortigate_license_type` - `payg` or `byol`; defaults to match `license_type` (`flex` uses BYOL)
   - `fortigate_vm_image` - Optional full image path to pin an exact image
   - `fortigate_machine_type` - VM instance type (supports n1-standard, n2-standard, n2d-standard, c3d-standard, c4-standard, c4a-standard families)
   - `enable_fips_ciphers` - Enable FIPS cipher mode (default: `false`)
   - `enable_loopback` - Use `lo0` for the external load balancer probe address (default: `false`)
1. Optionally customize VPC networks and subnets by uncommenting and modifying the `vpc_networks` and `subnets` variables in `terraform.tfvars`
1. Run `terraform init`.
1. Run `terraform plan`.
1. If the plan looks good, run `terraform apply`.

The prefix mentioned above is simply a memorable string of text to differentiate the resources deployed by this code.

The FortiGate VMs, log disks, and unmanaged instance groups are now created by
`../fortigate-module`. This template still owns the four VPCs, NAT, routes,
load balancers, and FortiOS configuration. The `moved.tf` blocks map the six
previous resource state addresses to the module. For an existing deployment,
review `terraform plan` for VM or disk replacement before applying, especially
when changing the image, machine type, or disk settings.

### Optional FortiGate configuration

Both settings are independent and default to `false`:

```hcl
enable_fips_ciphers = true
enable_loopback     = true
```

With loopback disabled, the external load balancer probe address is a secondary IP on `port1`. Enabling loopback moves that address and probe response to `lo0` and adds the related FortiGate address, service, and firewall policy.

For an existing deployment that uses the current FIPS and loopback configuration, set both variables to `true` before applying an upgrade.

### FortiGate image selection

The default `fortigate_version = "latest"` selects the newest published FortiGate image for the selected image license type. Set `fortigate_version = "76"` to use the latest patch in the `fortigate-76-byol` or `fortigate-76-payg` image family. Set `fortigate_vm_image` to a full image path to pin an exact build; that takes precedence over both image selection variables. A newer matching image can appear as an instance change on a later plan.

For PAYG with the newest published image:

```hcl
license_type           = "payg"
fortigate_license_type = "payg"
fortigate_version      = "latest"
```

### Licensing

There are three options for licensing the FortiGate VMs:

"flex" (default) - Set license_type to "flex" and add two unused FortiFlex tokens to the "flex_tokens" variable.  Ensure you are using the BYOL FortiGate image.  For Example:

```sh
flex_tokens = ["C5095E394QAZ3E640112", "DC65640C2QAZDD9CBC76"]
```

"byol" - Set license_type to "byol" and copy two valid fortigate licenses into the local directory.  Ensure you are using the BYOL FortiGate image. Update terraform.tfvars with the names of the licenses.  For example:

```sh
fortigate_license_files = {
  fgt1_instance    = { name = license1.lic }
  fgt2_instance = { name = license2.lic }
}
```

"payg" - Set license_type to "payg" and ensure that you are using the PAYG FortiGate Image

If you wish to deploy FortGates in only one zone, you can use the same value for "zone" and "zone2".

FortiGates can be managed by putting `https://<fortigate-public-ip>:8443` into the url bar of your favorite browser. These IP addresses will be part of the Terraform outputs upon using apply.

## Machine Type Support

This template supports six Google Cloud machine families for FortiGate deployments:

### Supported Machine Families:
- **n1-standard** - Intel processors (e.g., n1-standard-4)
- **n2-standard** - Intel processors (e.g., n2-standard-4, n2-standard-8)
- **n2d-standard** - AMD processors (e.g., n2d-standard-4)
- **c3d-standard** - AMD processors (e.g., c3d-standard-4)
- **c4-standard** - Intel processors, compute-optimized for high performance (e.g., c4-standard-4, c4-standard-8)
- **c4a-standard** - AMD processors, compute-optimized for high performance (e.g., c4a-standard-4, c4a-standard-8)

### Machine Family-Specific Optimizations:
- **N1, N2, and N2D families**: Use standard persistent disks (pd-standard)
- **C3D, C4, and C4A families**: Use hyperdisk-balanced disks
- The deployment needs four network interfaces; check the selected machine size and zone support.

### Choosing a Machine Type:
- Use **n2-standard** for general purpose deployments with moderate throughput requirements
- Use **n2d-standard** for an AMD general purpose deployment
- Use **c3d-standard** for an AMD compute optimized deployment
- Use **c4-standard** for high-performance deployments requiring maximum CPU performance with Intel processors
- Use **c4a-standard** for high-performance deployments with cost optimization using AMD processors

Example configurations:
```bash
fortigate_machine_type = "n2-standard-4"     # 4 vCPUs, 16 GB RAM, Intel
fortigate_machine_type = "c4-standard-4"     # 4 vCPUs, 16 GB RAM, Intel, High Performance
fortigate_machine_type = "c4a-standard-4"    # 4 vCPUs, 16 GB RAM, AMD, High Performance
```


## Network Architecture

This terraform will create new VPC networks and subnets with the following default configuration:

### VPC Networks Created:
- **untrust-vpc** (10.0.1.0/24) - External facing network for FortiGate port1
- **trust-vpc** (10.0.2.0/24) - Internal network for FortiGate port2
- **ha-vpc** (10.0.3.0/24) - HA synchronization network for FortiGate port3
- **mgmt-vpc** (10.0.4.0/24) - Management network for FortiGate port4

### Firewall Rules
The deployment includes firewall rules that allow all traffic on all networks. For production deployments, you should customize these rules based on your security requirements. Reference the FortiGate documentation for required ports:

https://docs.fortinet.com/document/fortigate/6.4.0/ports-and-protocols/303168/fortigate-open-ports

**Important**: TCP port 8008 is required on both trust and untrust networks for load balancer health checks.

### Customization
You can customize the VPC networks and subnet CIDR ranges by modifying the `vpc_networks` and `subnets` variables in your `terraform.tfvars` file. See `terraform.tfvars.example` for configuration examples.

### Cloud NAT
If your FortiGates need internet access for updates or licensing, you'll need to configure Cloud NAT gateways for the appropriate VPC networks after deployment.
