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
- Private Service Access connects each VPC to Google services. The primary
  Cloud SQL PostgreSQL 14 instance has private IP only, requires SSL and uses
  regional high availability. Terraform creates an `appdb` database; create
  users and credentials separately.
- Standard automated backups are configured daily, with 14 backups retained
  and point-in-time recovery enabled. Backups use the provider's default
  multi-region location, **not an explicitly selected Singapore location**.
  Check the actual backup location and organization policies in your project.
- Recovery initially provisions only networking and Private Service Access.
  A recovery GKE cluster and empty SQL restore target can be enabled manually.
  There is no automatic regional failover or continuous cross-region replica.

## Versions and limitations

The configuration requires Terraform 1.3 or later and pins Google provider
4.19.0. It configures PostgreSQL 14 and a minimum GKE version.

The configured GKE version may no longer be available for new clusters.
Before deployment, set `kubernetes_version` to a currently available version
for **both** regions, and review and update Terraform, provider and database
versions as needed. GKE can upgrade the control plane and nodes automatically;
the configured version is a minimum, not a permanent version lock. Verify
provider compatibility, regional availability and quota before deploying.
The node service account uses Google's required GKE node role.

## Prerequisites

Use an existing billing-enabled Google Cloud project. Enable the Compute
Engine, Kubernetes Engine, Cloud SQL Admin, Service Networking, IAM, Cloud
Resource Manager, Cloud Logging, Cloud Monitoring and Artifact Registry APIs.
The deployment identity needs permissions to create these resources, grant
project IAM roles and act as the GKE node service account. API enablement,
application image publishing, DNS, a VPN or private administration host, and
application deployment are outside this configuration.

Install Terraform and the Google Cloud CLI, authenticate with Application
Default Credentials (`gcloud auth application-default login`), and select the
project. For non-interactive use, prefer an appropriately scoped service
account or federation. Avoid service-account key files.

Copy `sample.tfvars` to `terraform.tfvars` and set your project ID and prefix.
Set a supported `kubernetes_version` in that file. Sample values contain no
credentials. Ensure the example CIDRs in `main.tf` do not overlap with any
networks you plan to connect; do not change CIDRs on an existing deployment
without planning the migration.

```sh
terraform init
terraform workspace new primary
terraform fmt -check -recursive
terraform validate
terraform plan -var-file=terraform.tfvars -out=primary.tfplan
terraform apply primary.tfplan
terraform output
```

Select the existing workspace on subsequent runs with
`terraform workspace select primary`. Use an encrypted, access-controlled
remote backend accessible during a regional outage. Workspaces alone do not
make state resilient. State and saved plans can contain sensitive cluster
information; protect them and never commit them.

Set the `postgres` user's password securely, then create a least-privileged
application user and grant it access to `appdb`. For example:

```sh
gcloud sql users set-password postgres --instance=YOUR_PRIMARY_DB \
  --project=YOUR_PROJECT_ID --prompt-for-password
```

The database user, its credentials and application secrets are not managed by
Terraform. Store and distribute credentials securely. Use TLS and verify the
server identity according to the Cloud SQL documentation.

The GKE API is private. Run `kubectl` from a host with private routing and DNS
to the control plane. If the host is outside the GKE node subnet, include its
CIDR in `authorized_control_plane_cidrs`; authorization does not create
network connectivity. The configuration does not create a bastion or VPN.
Use `gcloud container clusters get-credentials CLUSTER --region REGION
--internal-ip` from the connected host, with appropriate IAM and Kubernetes
RBAC permissions.

## Prepare pilot-light recovery

Copy `sample-recovery.tfvars` to `recovery.tfvars`. Set the **same** project ID
and prefix as primary and the same supported Kubernetes version. Keep both
recovery flags `false` initially. Then:

```sh
terraform workspace new recovery
terraform plan -var-file=recovery.tfvars -out=recovery.tfplan
terraform apply recovery.tfplan
terraform output
```

For later runs, select the recovery workspace and always pass
`-var-file=recovery.tfvars`. Keep this file and the state accessible during an
outage. Recovery networking and service resources incur charges.

## Manual regional recovery

Test this procedure before relying on it; restore time and data loss depend on
the latest available backup and actual recovery conditions. Standard backups
remain in the same project, so they do not protect against project deletion.
Backups do not replicate Kubernetes resources, container images, application
secrets or traffic configuration. Maintain independent recovery copies.

1. Select the recovery workspace. In `recovery.tfvars`, set both
   `enable_recovery_cluster` and `enable_recovery_database` to `true`. Apply
   using `terraform plan -var-file=recovery.tfvars -out=recovery.tfplan` and
   `terraform apply recovery.tfplan`. This creates an **empty** SQL instance
   in Singapore and a private GKE cluster. The target needs at least the source
   instance's vCPU and memory; both use the same tier by default, so review
   this if the primary has been resized. Keep the flags true while these
   resources are needed; switching them off plans their destruction.
2. Record `terraform output -raw database_name` as the recovery instance name.
   Find a successful standard backup of the primary instance:

   ```sh
   gcloud sql backups list --project=YOUR_PROJECT_ID --instance=YOUR_PRIMARY_DB
   ```

   Check its age and location. During a regional outage, consult Google's
   documentation for listing backups with a wildcard location.
3. Restore the selected backup **to the empty recovery instance**, never to
   the primary instance:

   ```sh
   gcloud sql backups restore BACKUP_ID \
     --project=YOUR_PROJECT_ID \
     --backup-instance=YOUR_PRIMARY_DB \
     --restore-instance=YOUR_RECOVERY_DB
   ```

   This overwrites all data and PITR logs on the target. Confirm the target
   name carefully. Restored users and databases come from the backup; the
   recovery Terraform configuration deliberately does not create `appdb`.
   Do not add networking flags to this existing-instance restore without
   checking the current Google Cloud documentation.
4. Verify the restored instance is in `asia-southeast1`, has only a private
   address on the recovery VPC, still requires SSL, and has the intended
   backups and PITR settings. Restore operations can change configuration.
   Check data and TLS connectivity from the recovery network, then review
   `terraform plan -var-file=recovery.tfvars` for drift before applying it.
5. Restore application manifests, credentials and images, validate the
   application, and manually switch traffic and database endpoints. Plan
   failback separately; do not allow both regions to accept conflicting writes.

Cloud SQL deletion protection is enabled. Destroying a managed database
requires an explicit configuration change and apply before a later destroy.
Backups may be deleted with the source instance; confirm retention separately.

## References

- [GKE private clusters](https://cloud.google.com/kubernetes-engine/docs/how-to/legacy/network-isolation)
- [Cloud SQL standard backups](https://cloud.google.com/sql/docs/postgres/backup-recovery/backup-options)
- [Cloud SQL restore instructions](https://cloud.google.com/sql/docs/postgres/backup-recovery/restoring)
- [Google provider 4.19.0](https://registry.terraform.io/providers/hashicorp/google/4.19.0)
