# Reverse Proxy VM to bridge Datastream and Cloud SQL private networks
resource "google_compute_instance" "reverse_proxy" {
  project      = var.project_id
  zone         = "${var.region}-b" # Choose a zone within the region
  name         = "datastream-sql-proxy"
  machine_type = "e2-highcpu-2"
  boot_disk {
    initialize_params {
      image = "debian-cloud/debian-11"
    }
  }

  network_interface {
    network    = google_compute_network.vpc_network.id
    subnetwork = google_compute_subnetwork.subnet.id
    # Add an access config to assign a public IP for internet access
    access_config {
      // Ephemeral IP
    }
  }

  # Startup script to install and run socat as a TCP proxy
  metadata_startup_script = <<-EOT
    #!/bin/bash
    apt-get update
    apt-get install -y socat postgresql-client google-cloud-sdk
    socat TCP-LISTEN:5432,fork TCP:${google_sql_database_instance.postgres_source.private_ip_address}:5432 &
  EOT

  allow_stopping_for_update = true

  # The proxy needs to start after the SQL instance is ready
  depends_on = [google_sql_database_instance.postgres_source]
}