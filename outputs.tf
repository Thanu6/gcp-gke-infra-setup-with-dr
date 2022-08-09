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

output "cluster_private_endpoint" {
  value     = local.create_gke ? module.gke[0].private_endpoint : null
  sensitive = true
}

output "database_name" {
  value = local.create_db ? module.database[0].name : null
}

output "database_private_ip" {
  value     = local.create_db ? module.database[0].private_ip : null
  sensitive = true
}
