# GCP Active/Active dual zone FortiGate POC

## How do you run these?

1. Log into GCP console and open a cloud shell.
1. Clone the parent repository with `git clone https://github.com/FortinetCloudCSE/GCP_Solutions.git`, then work in `GCP_Solutions/terraform/gcp-fgt-a-a`. This template loads the sibling `../fortigate-module` directory.
1. Copy `terraform.tfvars.example` to `terraform.tfvars` and update the required variables (project, region, zone, zone2, prefix, fortigate_version, fortigate_license_type, fortigate_machine_type).
1. Run `terraform get`.
1. Run `terraform init`.
1. Run `terraform plan`.
1. If the plan looks good, run `terraform apply`.

The FortiGate VMs, log disks, and unmanaged instance groups are now created by
`../fortigate-module`. The VPCs, addresses, firewall rules, load balancers,
Cloud NAT, and FortiOS configuration template remain here. The `moved.tf`
blocks map the six existing resource state addresses to the module. For an
existing deployment, run `terraform init` and review `terraform plan` before
applying. In particular, check for VM or disk replacement if you change the
machine type, image, or disk settings at the same time.

### Licensing

There are three options for licensing the FortiGate VMs:

The FortiGate image defaults to the latest image in the `fortigate-<version>-<license_type>` family in `fortigcp-project-001`. Set `fortigate_version` to a two digit FortiOS version such as `"74"` or `"76"`, and set `fortigate_license_type` to `"byol"` or `"payg"`. FortiFlex and BYOL bootstrapping both use a BYOL image. To pin an exact image, set `fortigate_vm_image` to its full `projects/.../global/images/...` path; this overrides the family selection. The image license type is separate from `license_type`, which controls bootstrapping.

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


### FGSP Note

By default, FGSP is disabled.  If you want to enable FGSP of this change the value of the **fgsp** variable to "true" in the terraform.tfvars file.

https://docs.fortinet.com/document/fortigate/7.6.2/administration-guide/668583/fgsp
