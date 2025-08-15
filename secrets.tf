resource "google_secret_manager_secret" "postgresdb_password_secret" {
  project   = var.project_id
  secret_id = "postgresdb-password"

  replication {
    auto {}
  }

  depends_on = [google_project_service.apis["secretmanager.googleapis.com"]]
}

data "google_secret_manager_secret_version_access" "postgresdb_password_version" {
  secret = google_secret_manager_secret.postgresdb_password_secret.secret_id
}