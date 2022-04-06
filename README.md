# GCP GKE infrastructure with disaster recovery

Terraform configuration for private GKE and Cloud SQL for PostgreSQL, with
Mumbai primary and manual pilot-light recovery in Singapore.

## Architecture

![GCP architecture](docs/gcp-architecture.png)

[Editable draw.io diagram](docs/gcp-architecture.drawio)

- Each environment has its own custom-mode VPC, regional subnet and separate
  secondary ranges for GKE Pods and Services. The ranges do not overlap.
- VPC routing supplies the default route to Google's default internet gateway;
  Cloud Router and Cloud NAT provide outbound access without public node IPs.
  GCP has no separately provisioned Internet Gateway or subnet route table
  equivalent here. NAT is not an egress firewall.
- GKE uses a regional control plane, private nodes and a private-only API.
  Its separate node pool has one node **per zone** by default. Nodes use a
  dedicated service account and Workload Identity is enabled.
