locals {
  configs = {
    primary = {
      region       = "asia-south1"
      node_cidr    = "10.40.0.0/20"
      pod_cidr     = "10.48.0.0/16"
      service_cidr = "10.49.0.0/20"
      master_cidr  = "172.16.0.0/28"
      psa_address  = "10.60.0.0"
    }
    recovery = {
      region       = "asia-southeast1"
      node_cidr    = "10.41.0.0/20"
      pod_cidr     = "10.50.0.0/16"
      service_cidr = "10.51.0.0/20"
      master_cidr  = "172.16.0.16/28"
      psa_address  = "10.61.0.0"
    }
  }

  config     = local.configs[var.deployment_mode]
  name       = "${var.name_prefix}-${var.deployment_mode}"
  create_gke = var.deployment_mode == "primary" || var.enable_recovery_cluster
  create_db  = var.deployment_mode == "primary" || var.enable_recovery_database
}

module "network" {
  source = "./modules/network"

  name         = local.name
  region       = local.config.region
  node_cidr    = local.config.node_cidr
  pod_cidr     = local.config.pod_cidr
  service_cidr = local.config.service_cidr
  psa_address  = local.config.psa_address
}

