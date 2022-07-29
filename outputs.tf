output "region" {
  value = local.config.region
}

output "network" {
  value = module.network.network_id
}

