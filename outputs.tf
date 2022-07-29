output "region" {
  value = local.config.region
}

output "network" {
  value = module.network.network_id
}

output "subnetwork" {
  value = module.network.subnetwork_id
}

