# GCP GKE infrastructure with disaster recovery

Terraform configuration for private GKE and Cloud SQL for PostgreSQL, with
Mumbai primary and manual pilot-light recovery in Singapore.

## Architecture

![GCP architecture](docs/gcp-architecture.png)

[Editable draw.io diagram](docs/gcp-architecture.drawio)

- Each environment has its own custom-mode VPC, regional subnet and separate
  secondary ranges for GKE Pods and Services. The ranges do not overlap.
