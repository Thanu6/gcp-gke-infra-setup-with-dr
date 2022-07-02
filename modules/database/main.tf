resource "google_sql_database_instance" "this" {
  name                = "${var.name}-db"
  region              = var.region
  database_version    = "POSTGRES_14"
  deletion_protection = true

  settings {
    tier              = "db-custom-2-7680"
    availability_type = "REGIONAL"
    disk_autoresize   = true

    ip_configuration {
      ipv4_enabled    = false
      private_network = var.network
      require_ssl     = true
    }

    backup_configuration {
      enabled                        = true
      point_in_time_recovery_enabled = true
      start_time                     = "20:00"

      backup_retention_settings {
        retained_backups = 14
        retention_unit   = "COUNT"
      }
    }
  }
}

resource "google_sql_database" "application" {
  count    = var.create_application_database ? 1 : 0
  name     = "appdb"
  instance = google_sql_database_instance.this.name
}
