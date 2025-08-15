# Cloud SQL PostgreSQL Instance
resource "google_sql_database_instance" "postgres_source" {
  project             = var.project_id
  name                = "pg-source-datastream-${random_string.db_instance_suffix.result}"
  region              = var.region
  database_version    = "POSTGRES_15"
  deletion_protection = false

  settings {
    tier              = "db-f1-micro" # Smallest, cheapest tier
    availability_type = "ZONAL"       # Less availability, but cheaper
    disk_autoresize   = false
    disk_size         = 10 # Smallest disk size
    disk_type         = "PD_SSD"
    activation_policy = "ALWAYS"

    ip_configuration {
      ipv4_enabled       = false # Disable public IP
      private_network    = google_compute_network.vpc_network.id
      allocated_ip_range = google_compute_global_address.private_ip_address.name
    }

    # IMPORTANT: Enable Logical Decoding for CDC
    database_flags {
      name  = "cloudsql.logical_decoding"
      value = "on"
    }
  }

  depends_on = [
    google_project_service.apis["sqladmin.googleapis.com"],
    google_service_networking_connection.private_vpc_connection
  ]
}

resource "google_sql_database" "cdc_db" {
  project  = var.project_id
  instance = google_sql_database_instance.postgres_source.name
  name     = "cdc_db"
}

resource "google_sql_user" "cdc_user" {
  project  = var.project_id
  instance = google_sql_database_instance.postgres_source.name
  name     = "cdc_user"
  password = data.google_secret_manager_secret_version_access.postgresdb_password_version.secret_data
}
