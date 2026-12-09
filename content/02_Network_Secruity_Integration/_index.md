---
title: "Ch 2 FortiGate Network Security Integration"
linkTitle: "Ch 2: FortiGate NSI"
weight: 9
---

![FortiGate Network Security Integration architecture](drawing.png)

## Solution Description

Google Cloud Network Security Integration (NSI) steers selected traffic from workload VPCs to FortiGate VMs for inspection. The [current Terraform template](https://github.com/FortinetCloudCSE/GCP_Solutions/tree/dgedits/terraform/gcp-fgt-nsi) is in `terraform/gcp-fgt-nsi`. A single `terraform apply` creates the FortiGate infrastructure, NSI producer and consumer resources, firewall policy, and optional demo workload. No NSI setup or cleanup shell scripts are required. The FortiGate VMs and their unmanaged instance groups use the shared `terraform/fortigate-module`.

Google calls this an [in-band integration](https://docs.cloud.google.com/network-security-integration/docs/in-band/in-band-integration-overview): matching packets enter the inspection path before reaching their destination, without changing the workload VPC's routes. The FortiGate infrastructure is the **service producer**; each workload VPC associated with it is a **service consumer**.

## How Traffic Reaches the FortiGates

1. A global network firewall policy associated with a workload VPC uses `apply_security_profile_group` rules to select ingress and egress traffic for inspection.
2. The security profile group contains a custom intercept profile. That profile references an intercept endpoint group, which points to the producer's intercept deployment group. The workload VPC is also associated with the endpoint group.
3. An intercept deployment in each configured zone points to an internal UDP load balancer forwarding rule on port 6081. Google Cloud sends matching packets to the producer with GENEVE encapsulation; the original source and destination addresses remain inside the encapsulated packet.
4. The load balancer sends traffic to healthy FortiGate backends. Its regional backend service uses client IP session affinity and a TCP health check on port 8080. A permitted packet returns to the consumer through direct server return.

Both the firewall policy and endpoint group associations must refer to the same consumer VPC. Intercepted TCP connections must begin with a SYN packet; unknown non-SYN packets are dropped. See Google's [in-band integration overview](https://docs.cloud.google.com/network-security-integration/docs/in-band/in-band-integration-overview) for the packet flow and requirements.

Each key in the `zones` map creates one FortiGate VM and one unmanaged instance group. A FortiGate has an inspection interface in the inspection VPC and a management interface with an external IP in the management VPC. Cloud NAT provides internet egress for the inspection interface.

## Resources Deployed

| Component | Purpose |
| --- | --- |
| Inspection VPC and subnet | Carry the FortiGate data interfaces; the default subnet is `10.50.160.0/24`. |
| Management VPC and subnet | Carry the FortiGate management interfaces; the default subnet is `10.50.180.0/24`. |
| FortiGate VMs and unmanaged instance groups | One VM and one group per configured zone, with no autoscaling. |
| Internal UDP load balancer | Regional backend service, health check, reserved frontend IP, and forwarding rule per zone. |
| Cloud Router and Cloud NAT | Provide egress from the inspection VPC for FortiGate services and updates. |
| NSI producer resources | Intercept deployment group and one intercept deployment per zone. |
| NSI consumer resources | Endpoint group, endpoint group associations, custom intercept security profile and group, global network firewall policy with ingress and egress rules, and policy associations. |
| Optional demo workload | Web and web2 VPCs (`10.12.0.0/24` and `10.13.0.0/24`) with Debian `e2-small` web servers running Apache and iperf3. An NCC hub and VPC spokes connect them in a full mesh. |

Terraform enables the required Compute Engine, Network Security, and Cloud Resource Manager APIs. It enables the Network Connectivity API when NCC spokes are needed. The NSI resources and associations are managed in the same Terraform state as the VMs and networks.

The sample's Cloud NAT serves the FortiGate inspection interface. Plan internet egress for workload VPCs separately. Packet Intercept adds packet processing overhead, and regional network firewall policies do not support it. See the [Google Cloud limitations](https://docs.cloud.google.com/network-security-integration/docs/in-band/in-band-integration-overview#limitations).

## Deploy the Sample

You need a Google Cloud project with billing, Terraform 1.3 or later, Google Cloud credentials, and permissions to create the resources above. Security profiles and groups use **project scope** by default. Set `organization_id` and grant organization permissions only if you choose `nsi_security_profile_scope = "organization"`. The [template README](https://github.com/FortinetCloudCSE/GCP_Solutions/tree/dgedits/terraform/gcp-fgt-nsi) has the detailed prerequisites.

```sh
git clone --branch dgedits https://github.com/FortinetCloudCSE/GCP_Solutions.git
cd GCP_Solutions/terraform/gcp-fgt-nsi
cp terraform.tfvars.example terraform.tfvars
```

Set `project_id`, `region`, a secure `admin_password`, and the FortiGate image and machine type in `terraform.tfvars`. Define every FortiGate zone once in the `zones` map. An empty entry works for PAYG; add `flx_tok` inside an entry only when that VM uses a FortiFlex token:

```hcl
project_id             = "your-gcp-project-id"
region                 = "us-central1"
admin_password         = "YourSecurePasswordHere!"
fortigate_license_type = "payg"
fortigate_machine_type = "n2d-standard-4"

zones = {
  "us-central1-a" = {}
  "us-central1-b" = {}
  "us-central1-c" = {}
}
```

The template supports `n1-standard-*`, `n2-standard-*`, `n2d-standard-*`, `c3d-standard-*`, `c4-standard-*`, and `c4a-standard-*` FortiGate machine types. The shared module selects `pd-standard` boot disks for N1/N2/N2D and `hyperdisk-balanced` for C3D/C4/C4A. Choose a machine type available in every configured zone. BYOL images still require valid licensing; a FortiFlex token is only one licensing option.

Run Terraform from `terraform/gcp-fgt-nsi`:

```sh
terraform init
terraform plan
terraform apply
terraform output
```

`terraform apply` creates the NSI deployment group, deployments, endpoint group, security profile and group, firewall policy and rules, and consumer associations. `terraform output nsi_resources` shows their IDs and attachments. `terraform output fortigate_instances` shows the management IP for each VM; open `https://<management_ext_ip>:8443` and sign in as `admin` with the configured password.

### Routing and VPC Firewall

The demo web and web2 VPCs are connected by an NCC **MESH** hub and VPC spokes. The current template does not create a direct VPC peering between them. If you are migrating an older demo deployment that has peering, remove the peering before creating NCC spokes; Google Cloud does not allow those VPCs to be both directly peered and spokes on the same hub. See the [template migration steps](https://github.com/FortinetCloudCSE/GCP_Solutions/tree/dgedits/terraform/gcp-fgt-nsi#network-connectivity-center).

NSI intercepts matching egress traffic before the consumer's NAT and routing decisions, and matching ingress traffic after routing. The inspected packet returns to the consumer VPC, where normal routing and NAT continue. Consumer VPCs therefore need routes to their destinations: the demo VMs use their VPC's default internet route for internet traffic and NCC exchanged routes for traffic between the demo VPCs. NCC supplies connectivity; it does not select traffic for inspection.

Google Cloud evaluates hierarchical firewall policies and regional system firewall policies first. The consumer VPC's **network firewall policy enforcement order** controls where its global network firewall policy sits relative to classic VPC firewall rules:

| Enforcement order | Evaluation order after hierarchical and regional system policies |
| --- | --- |
| `AFTER_CLASSIC_FIREWALL` (default) | Classic VPC firewall rules → global network firewall policy → regional network firewall policies → implied rules |
| `BEFORE_CLASSIC_FIREWALL` | Global network firewall policy → regional network firewall policies → classic VPC firewall rules → implied rules |

Terraform creates a global network firewall policy with an ingress rule at priority 10 and an egress rule at priority 11. Both use `apply_security_profile_group` for traffic matching `0.0.0.0/0`. An earlier matching classic allow or deny rule can prevent NSI inspection when the VPC uses `AFTER_CLASSIC_FIREWALL`. The demo VPCs have broad classic allow rules, so set **`BEFORE_CLASSIC_FIREWALL` on each consumer VPC**. The current template does not set this VPC enforcement-order property. Set it in Google Cloud Console, or use `gcloud compute networks update` if you use the CLI. Find the demo network names with `terraform output vpc_networks`; apply the same setting to any existing consumer VPC. See Google's [firewall evaluation order](https://docs.cloud.google.com/firewall/docs/firewall-policies-rule-eval-order) and [NSI consumer configuration](https://docs.cloud.google.com/network-security-integration/docs/in-band/configure-consumer-service).

### Inspect Existing Workload VPCs

Set `deploy_web_servers = false` to omit the demo VPCs and servers. List existing workload VPC names in `nsi_consumer_vpc_names` to attach the NSI endpoint group and firewall policy. Add them to `ncc_existing_vpc_names` only if they should also exchange private routes through the NCC hub:

```hcl
deploy_web_servers     = false
nsi_consumer_vpc_names = ["prod-vpc", "staging-vpc"]
ncc_existing_vpc_names = ["prod-vpc", "staging-vpc"]
```

These VPCs must already exist in `project_id`. The inspection and management VPCs cannot be NSI consumers. Review the sample firewall policy before associating production VPCs: its rules match all IPv4 ingress and egress traffic, and a VPC can have only one global network firewall policy association. Restrict the sample's permissive VPC firewall rules for your environment.

If the former shell workflow already created NSI resources, import those resources into Terraform state before applying this configuration. See the [setup guide](https://github.com/FortinetCloudCSE/GCP_Solutions/blob/dgedits/terraform/gcp-fgt-nsi/SETUP_GUIDE.md#existing-deployments).

## Cleanup

Review the proposed destroy, then remove Terraform-managed resources and associations with:

```sh
terraform plan -destroy
terraform destroy
```

Terraform removes the consumer associations and NSI resources as part of the same deployment. The old `cleanup-nsi.sh` script is not needed. Resources created outside this Terraform state need to be imported or managed separately.
