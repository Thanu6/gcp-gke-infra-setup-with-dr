output "name" {
  value = google_container_cluster.this.name
}

output "private_endpoint" {
  value = google_container_cluster.this.private_cluster_config[0].private_endpoint
}
