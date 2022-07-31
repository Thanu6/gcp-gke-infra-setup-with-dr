output "region" {
  value = local.config.region
}

output "network" {
  value = module.network.network_id
}

output "subnetwork" {
  value = module.network.subnetwork_id
}

output "cluster_name" {
  value = local.create_gke ? module.gke[0].name : null
}

