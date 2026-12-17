---
title: "Ch 4 FortiGate Active-Active with Network Connectivity Center"
linkTitle: "Ch 4: FortiGate Active-Active with NCC"
weight: 11
---

## Solution Description

This sample deploys two active FortiGate VMs in separate Google Cloud zones. Each FortiGate has an interface in an **Untrust VPC** and an interface in a **Trust VPC**. An external passthrough Network Load Balancer distributes inbound traffic to the FortiGates; an internal passthrough Network Load Balancer (ILB) in the Trust VPC receives traffic sent for inspection. Both load balancers use the FortiGates' unmanaged instance groups as backends and an HTTP health check on port `8008` by default.

Network Connectivity Center (NCC) connects the Trust VPC and two application VPCs through a hub with the **STAR** preset topology. The Trust VPC belongs to the `center` group. Application VPC 1 and Application VPC 2 belong to the `edge` group. This arrangement gives each application VPC a path to the FortiGate Trust VPC without making the two edge spokes a direct mesh.

![FortiGate active-active deployment with an NCC star hub and two application VPC spokes](ncc-aa.png)

The diagram shows the logical connections. The external load balancer is in front of the Untrust interfaces; the internal load balancer is in the Trust VPC in front of the Trust interfaces.

This architecture is particulary useful for customers who wish to use FortiGate for Internet Egress.  Because Fortigate is not a router spoke, we don't have the ability to advertise remote routes learned over VPN to the NCC Cloud Router.  Instead, we have used a static default route in the application VPCs.  This architecture also sends East/west (inter VPC) traffic through FortiGate.  The policies deployed in the current template allow all traffic outbound to the internet (for application VM bootstrapping) and all east/west traffic between VPCs.  In a production environment, these policies would be much more granular and would apply IPS and other Layer 7 protections.

## Network and Routing

| VPC | Default subnet | NCC role | Purpose |
| --- | --- | --- | --- |
| Untrust | `10.15.0.0/24` | No spoke | FortiGate external interfaces and internet egress |
| Trust | `10.15.1.0/24` | Center spoke | FortiGate internal interfaces and ILB |
| Application 1 | `10.15.2.0/24` | Edge spoke | First private test VM |
| Application 2 | `10.15.3.0/24` | Edge spoke | Second private test VM |

The application subnet ranges are configurable through `application_subnet_cidrs`; they must not overlap other spoke ranges. Each application VPC has a custom `0.0.0.0/0` static route with the **Trust ILB IP** as its next hop. The Trust VPC also has a default route to its ILB. The FortiGate bootstrap configuration includes routes back to both application subnets through the Trust interface.

For outbound traffic, an application VM sends packets to the Trust ILB. The ILB selects a healthy FortiGate, which applies its Trust-to-Untrust policy and source NAT before sending traffic toward the internet. The Untrust VPC also contains a Cloud Router and Cloud NAT for resources there that lack external IPs; the application VMs use the FortiGate path.

The FortiGate bootstrap template includes a Trust-to-Trust policy for traffic between the application spokes. FortiOS bootstrap metadata is applied when a FortiGate first starts; changing that template later does not configure an already-running FortiGate. Check the policy on both running FortiGates before testing cross-spoke HTTP or iperf traffic. Likewise, publishing an application through the external load balancer requires the appropriate inbound FortiGate policy.

## Test VMs and Browser SSH

Terraform creates one Ubuntu 24.04 `e2-micro` VM in each application VPC. Neither VM has a public IP. Cloud-init installs `apache2` and `iperf`, then starts Apache. Application VPC firewall rules allow HTTP on TCP `80`, iperf on TCP `5001`, and ICMP from the two application subnet ranges.

Browser SSH uses Identity-Aware Proxy (IAP). Terraform enables the IAP API, allows SSH on TCP `22` from `35.235.240.0/20`, and adds a more specific route for IAP tunnel replies through Google's default internet gateway. In **Compute Engine > VM instances**, click **SSH** for either application VM. The signed-in user needs VM access and `roles/iap.tunnelResourceAccessor`; projects using OS Login also require an appropriate OS Login role. If package installation has not completed, inspect `/var/log/cloud-init-output.log` on the VM.

## FortiGate High Availability

Both FortiGates actively serve load balancer traffic. The bootstrap configuration enables FGSP session synchronization by default (`fgsp = "true"`) and configures a health probe response for the load balancers. Health-based backend selection and FGSP help preserve service during a node failure, but existing connection behavior should be tested for the application. The external forwarding rule uses `L3_DEFAULT`; the internal forwarding rule and backend service use `TCP` because Google Cloud does not accept an `L3_DEFAULT` forwarding rule as a static route next hop.

## Terraform Resources Deployed

- Four VPCs and four subnets: Untrust, Trust, and two application networks.
- Two FortiGate VMs, their log disks, and one unmanaged instance group per FortiGate.
- An external and an internal passthrough Network Load Balancer with regional backend services, forwarding rules, and a health check.
- One NCC STAR hub with one center spoke and two edge spokes.
- Default routes through the Trust ILB for the Trust and application VPCs, plus IAP return routes in the application VPCs.
- Two private application VMs, application firewall rules, a Cloud Router, and Cloud NAT.

## Deploy Sample Terraform

The Terraform configuration is in `terraform/gcp-fgt-ncc-a-a-int-egr` and uses the shared `terraform/fortigate-module`.

1. Clone the repository and change to `terraform/gcp-fgt-ncc-a-a-int-egr`.
1. Copy `terraform.tfvars.example` to `terraform.tfvars`. Set the project, region, two zones, prefix, FortiGate machine type, password, and licensing values. Keep all four subnet ranges nonoverlapping.
1. Run `terraform init`, then review `terraform plan` and run `terraform apply`.
1. Use `terraform output application_vms` for the test VM names and private IPs. `terraform output ncc_spokes` and `terraform output ilb_address` show the NCC attachments and ILB next hop.

`fortigate_license_type` selects the FortiGate image license (`byol` or `payg`). `license_type` selects the bootstrap licensing method (`flex`, `byol`, or `payg`). FortiFlex uses a BYOL image with `license_type = "flex"` and two tokens.
