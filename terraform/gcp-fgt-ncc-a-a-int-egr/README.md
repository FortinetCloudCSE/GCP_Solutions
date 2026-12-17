# FortiGate active/active with NCC star topology

This directory builds on `../gcp-fgt-a-a` and uses `../fortigate-module` for two FortiGate VMs in separate zones. It creates an external passthrough Network Load Balancer for ingress, an internal passthrough Network Load Balancer in the Trust VPC for egress, and a Cloud NAT in the Untrust VPC.

The NCC hub uses the **STAR** preset topology. The Trust VPC is in the `center` group. Two application VPCs are in the `edge` group, each with a subnet and a custom `0.0.0.0/0` static route whose next hop is the Trust ILB IP. FortiGate receives routes back to both application subnets through its Trust interface. The existing Trust VPC default route also points to the ILB.

The internal forwarding rule and backend service use `TCP`. Google Cloud rejects an `L3_DEFAULT` forwarding rule as a static route next hop. The external forwarding rule remains `L3_DEFAULT` for ingress.

## Deploy

1. Copy `terraform.tfvars.example` to `terraform.tfvars` and set the project, region, zones, credentials, and licensing values. The two application CIDRs must be unique and must not overlap other NCC spoke ranges.
2. Run `terraform init`, `terraform plan`, and `terraform apply` from this directory.
3. Check `terraform output ncc_spokes`, `terraform output application_vpcs`, `terraform output application_vms`, and `terraform output ilb_address`.

The Google and Google Beta providers must support NCC STAR hubs, spoke groups, and cross-VPC ILB next hops. The application routes use the Beta provider because the next hop is specified by IP in a connected VPC. Google Cloud must accept the Trust ILB as a next hop from the application spokes; verify the first plan and apply in your project. Project policy and API availability can affect that operation.

Each application VPC has one Ubuntu 24.04 `e2-micro` VM without a public IP. Cloud-init retries package installation while FortiGate egress starts, then installs Apache 2 and iperf and starts Apache. The application firewall rules allow IAP SSH from `35.235.240.0/20`, and HTTP, iperf TCP port 5001, and ICMP from the two application subnet ranges. A more specific route sends IAP tunnel replies to Google's default internet gateway. The FortiGate bootstrap template includes a port2-to-port2 policy for cross-spoke tests; check that this policy is present on both running FortiGates, because Terraform does not reapply bootstrap metadata to existing VMs.

To open browser SSH, go to **Compute Engine > VM instances** and click **SSH** for either application VM. The signed-in user needs permission to use the VM and IAP TCP forwarding, including `roles/iap.tunnelResourceAccessor`; if OS Login is enabled by project policy, they also need the appropriate OS Login role. The VMs have no external IPs, so package installation depends on working FortiGate egress. Check `/var/log/cloud-init-output.log` if installation does not complete.

The FortiGate Trust and Untrust firewall rules follow the permissive proof-of-concept example and should be narrowed for production. FGSP session synchronization is enabled by default; set `fgsp = "false"` to turn it off.
