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

module "gke" {
  source = "./modules/gke"
  count  = local.create_gke ? 1 : 0

  project_id                     = var.project_id
  name                           = local.name
  region                         = local.config.region
  network                        = module.network.network_id
  subnetwork                     = module.network.subnetwork_id
  pod_range_name                 = module.network.pod_range_name
  service_range_name             = module.network.service_range_name
  master_cidr                    = local.config.master_cidr
  kubernetes_version             = var.kubernetes_version
  authorized_control_plane_cidrs = var.authorized_control_plane_cidrs

  depends_on = [module.network]
}

module "database" {
  source = "./modules/database"
  count  = local.create_db ? 1 : 0

  name                        = local.name
  region                      = local.config.region
  network                     = module.network.network_id
  create_application_database = var.deployment_mode == "primary"

  depends_on = [module.network]
}
