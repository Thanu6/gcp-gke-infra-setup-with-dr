# GCP GKE infrastructure

Terraform configuration for a private GKE environment with PostgreSQL and
disaster recovery.

## Architecture

![GCP architecture](docs/gcp-architecture.png)

[Editable draw.io diagram](docs/gcp-architecture.drawio)

## Resources

- Custom-mode VPC with a regional subnet and secondary Pod and Service ranges
- Cloud Router and Cloud NAT for outbound traffic
- Private regional GKE cluster with a dedicated node service account
- Private Cloud SQL PostgreSQL instance with regional high availability
- Private Service Access for Cloud SQL
- Daily Cloud SQL backups, 14 retained backups and point-in-time recovery
- Pilot-light recovery networking in Singapore

The primary region is Mumbai (`asia-south1`) and the recovery region is
Singapore (`asia-southeast1`). Each environment uses a separate VPC and
non-overlapping address ranges. GCP uses VPC routing and Cloud NAT rather than
a separately provisioned Internet Gateway.

## Project structure

The root configuration connects the modules in `modules/`:

- `network` - VPC, subnet, Cloud Router, Cloud NAT and Private Service Access
- `gke` - private cluster, node pool and node service account
- `database` - Cloud SQL PostgreSQL instance and application database

## Deployment

The configuration uses Terraform 1.3 or later, Google provider 4.19.0,
PostgreSQL 14 and GKE minimum version `1.24.5-gke.600`. The GKE cluster uses
the Regular release channel and a node pool with one node per zone.

Use an existing billing-enabled Google Cloud project and install Terraform and
the Google Cloud CLI. Authenticate with Application Default Credentials and
select the project:

```sh
gcloud auth application-default login
gcloud config set project YOUR_PROJECT_ID
```

Enable the required APIs:

```sh
gcloud services enable \
  compute.googleapis.com container.googleapis.com sqladmin.googleapis.com \
  servicenetworking.googleapis.com iam.googleapis.com \
  cloudresourcemanager.googleapis.com logging.googleapis.com \
  monitoring.googleapis.com artifactregistry.googleapis.com \
  --project=YOUR_PROJECT_ID
```

The deployment identity needs permissions to create resources, grant project
IAM roles and use the GKE node service account. Copy `sample.tfvars` to
`terraform.tfvars` if you do not already have one. Set `project_id` and
`name_prefix`, and check that the address ranges in `main.tf` do not overlap
with networks you plan to connect.

Initialize Terraform, review the plan and apply it:

```sh
terraform init
terraform workspace new primary
terraform fmt -check -recursive
terraform validate
terraform plan -var-file=terraform.tfvars -out=primary.tfplan
terraform apply primary.tfplan
terraform output
```

The workspace command is needed only once; use `terraform workspace select
primary` on subsequent runs. If using a remote backend, configure it before
initialization. Protect Terraform state and saved plans, which can contain
sensitive cluster information.

Terraform creates the `appdb` database. Set the `postgres` password securely,
then create an application user and grant it access to the database:

```sh
gcloud sql users set-password postgres --instance=YOUR_PRIMARY_DB \
  --project=YOUR_PROJECT_ID --prompt-for-password
```

Database users, application credentials and secrets are managed separately.
Use TLS for database connections.

The GKE API is private. Access with `kubectl` requires private connectivity to
the cluster; this project does not create a VPN or access host. Add the
administration host's CIDR to `authorized_control_plane_cidrs` when required,
and obtain credentials from the connected host:

```sh
gcloud container clusters get-credentials YOUR_CLUSTER \
  --region=asia-south1 --project=YOUR_PROJECT_ID --internal-ip
```

## Disaster recovery

Cloud SQL backups run daily at 20:00 UTC. The configuration retains 14 backups
and enables point-in-time recovery. Backups use the default multi-region
location; check the actual backup location in your project. Regional recovery
is manual and depends on the latest available backup.

Prepare recovery networking in a separate Terraform workspace. Copy
`sample-recovery.tfvars` to `recovery.tfvars`, set the same `project_id` and
`name_prefix` as the primary environment, and leave the recovery flags set to
`false`:

```sh
terraform workspace new recovery
terraform plan -var-file=recovery.tfvars -out=recovery.tfplan
terraform apply recovery.tfplan
terraform output
```

For subsequent runs, select the recovery workspace and pass
`-var-file=recovery.tfvars`. Keep state and recovery configuration accessible
during a primary-region outage; workspaces alone do not provide regional
redundancy. Recovery networking incurs charges while the cluster and database
are disabled.

To recover in Singapore:

1. Select the recovery workspace. Set `enable_recovery_cluster` and
   `enable_recovery_database` to `true` in `recovery.tfvars`, then plan and
   apply with that file. Terraform creates a private GKE cluster and an empty
   Cloud SQL restore target. Keep the flags enabled while these resources are
   needed.
2. Record the recovery instance name with `terraform output -raw database_name`.
   List the primary instance's backups and select a successful backup:

   ```sh
   gcloud sql backups list --project=YOUR_PROJECT_ID --instance=YOUR_PRIMARY_DB
   ```

3. Restore the backup to the recovery instance:

   ```sh
   gcloud sql backups restore BACKUP_ID \
     --project=YOUR_PROJECT_ID \
     --backup-instance=YOUR_PRIMARY_DB \
     --restore-instance=YOUR_RECOVERY_DB
   ```

   The restore overwrites the target instance's data and point-in-time recovery
   logs. Confirm the target name before restoring. The target must have at
   least the source instance's vCPU and memory.
4. Verify the restored instance's private network, SSL and backup settings,
   then check database connectivity. Review the recovery Terraform plan for
   any configuration changes.
5. Restore application manifests, credentials and images, validate the
   application, and update database and traffic endpoints.

There is no automatic regional failover. Kubernetes resources, application
images, secrets and traffic configuration are not replicated by this project.
Maintain recovery copies and test the restore procedure.
