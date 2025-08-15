# Private Connectivity Config for Datastream
# Allows Datastream service to connect to your VPC network
resource "google_datastream_private_connection" "default" {
  project               = var.project_id
  location              = var.region
  private_connection_id = "datastream-private-conn"
  display_name          = "Datastream Private Connection"
  labels                = {}
  vpc_peering_config {
    vpc    = google_compute_network.vpc_network.id
    subnet = var.datastream_private_ip_range #Choose an appropriate free range in your VPC
  }

  depends_on = [
    google_project_service.apis["datastream.googleapis.com"],
    google_service_networking_connection.private_vpc_connection
  ]
}

# Source Connection Profile (PostgreSQL)
resource "google_datastream_connection_profile" "source_postgres" {
  project               = var.project_id
  location              = var.region
  connection_profile_id = "pg-source-profile"
  display_name          = "Postgres Source Profile"

  postgresql_profile {
    hostname = google_compute_instance.reverse_proxy.network_interface[0].network_ip # Connect via the proxy
    port     = 5432
    username = google_sql_user.cdc_user.name
    password = var.postgresdb_password
    database = google_sql_database.cdc_db.name
  }

  private_connectivity {
    private_connection = google_datastream_private_connection.default.id
  }

  depends_on = [
    google_sql_database_instance.postgres_source,
    google_datastream_private_connection.default,
  ]
}

# Target Connection Profile (BigQuery)
resource "google_datastream_connection_profile" "target_bigquery" {
  project               = var.project_id
  location              = var.region
  connection_profile_id = "bq-target-profile"
  display_name          = "BigQuery Target Profile"

  # This block is required to designate the profile type as BigQuery,
  # but it takes no arguments itself.
  bigquery_profile {}

  depends_on = [google_project_service.apis["datastream.googleapis.com"]]
}

# Target Connection Profile (GCS)
resource "google_datastream_connection_profile" "target_gcs" {
  project               = var.project_id
  location              = var.region
  connection_profile_id = "gcs-target-profile"
  display_name          = "GCS Target Profile"

  gcs_profile {
    bucket    = google_storage_bucket.sandbox_bucket.name
    root_path = "/cdc-data" # Optional: specify a folder within the bucket
  }

  depends_on = [google_storage_bucket.sandbox_bucket]
}


# Datastream Stream ---
resource "google_datastream_stream" "pg_to_bq_datastream" {
  project      = var.project_id
  location     = var.region
  stream_id    = "datastream-pg-to-bq"
  display_name = "Datastream PG -> BQ"

  source_config {
    source_connection_profile = google_datastream_connection_profile.source_postgres.id
    postgresql_source_config {
      # Replicate everything in the 'public' schema (adjust as needed)
      include_objects {
        postgresql_schemas {
          schema = "public"
          postgresql_tables {
            table = "customers"
            postgresql_columns {
              column      = "customer_id"
              primary_key = true
            }
            postgresql_columns {
              column = "first_name"
            }
            postgresql_columns {
              column = "last_name"
            }
            postgresql_columns {
              column = "email"
            }
            postgresql_columns {
              column = "registration_date"
            }
            postgresql_columns {
              column = "last_updated"
            }
          }
        }
      }
      # exclude_objects {} # Optionally exclude specific tables


      max_concurrent_backfill_tasks = 1

      # Publication/Replication slot details are important for log retention
      publication      = var.dpostgresdb_publication_name
      replication_slot = var.postgresdb_replication_slot_name # Use the BQ-specific slot
    }
  }

  destination_config {
    destination_connection_profile = google_datastream_connection_profile.target_bigquery.id
    bigquery_destination_config {

      data_freshness = "900s" # Corresponds to max_staleness (e.g., 15 minutes). Lower values cost more BQ compute.

      source_hierarchy_datasets {
        dataset_template {
          location          = var.region
          dataset_id_prefix = "${google_bigquery_dataset.datastream_target.dataset_id}_cdc_" # Example prefix
        }
      }

      # append_only = {} # Simplest append-only setup
      merge {}

    }
  }

  # Start paused, or create running (create_without_validation = true might be needed if source is empty)
  desired_state = "NOT_STARTED"

  backfill_all {}

  depends_on = [
    google_datastream_connection_profile.source_postgres,
    google_datastream_connection_profile.target_bigquery,
    google_bigquery_dataset.datastream_target,
  ]
}


output "cloud_sql_instance_name" {
  value = google_sql_database_instance.postgres_source.name
}

output "cloud_sql_private_ip" {
  value = google_sql_database_instance.postgres_source.private_ip_address
}

output "bigquery_dataset_id" {
  value = google_bigquery_dataset.datastream_target.dataset_id
}

output "datastream_stream_name" {
  value = google_datastream_stream.pg_to_bq_datastream.name
}

# Datastream Stream (PG -> GCS) ---
resource "google_datastream_stream" "pg_to_gcs_datastream" {
  project      = var.project_id
  location     = var.region
  stream_id    = "datastream-pg-to-gcs"
  display_name = "Datastream PG -> GCS"

  source_config {
    source_connection_profile = google_datastream_connection_profile.source_postgres.id
    postgresql_source_config {
      include_objects {
        postgresql_schemas {
          schema = "public"
          postgresql_tables {
            table = "customers"
          }
        }
      }
      exclude_objects {
        postgresql_schemas {
          schema = "public"
          postgresql_tables {
            table = "customers"
            postgresql_columns {
              column = "email"
            }
          }
        }
      }
      publication      = var.dpostgresdb_publication_name
      replication_slot = var.postgresdb_gcs_replication_slot_name # Use the GCS-specific slot
    }
  }

  destination_config {
    destination_connection_profile = google_datastream_connection_profile.target_gcs.id
    gcs_destination_config {
      path                   = "/raw-events" # Subdirectory for this stream's data
      file_rotation_mb       = 10            # Create a new file every 10MB
      file_rotation_interval = "60s"         # Or every 60 seconds

      json_file_format {
        schema_file_format = "NO_SCHEMA_FILE"
        compression        = "GZIP"
      }
    }
  }

  desired_state = "NOT_STARTED"

  backfill_all {} # Backfill all existing data from the source

  depends_on = [
    google_datastream_connection_profile.source_postgres,
    google_datastream_connection_profile.target_gcs,
  ]
}