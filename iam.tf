resource "google_secret_manager_secret_iam_member" "datastream_secret_accessor" {
  project   = google_secret_manager_secret.postgresdb_password_secret.project   # Use project from secret resource
  secret_id = google_secret_manager_secret.postgresdb_password_secret.secret_id # Reference the secret resource

  role   = "roles/secretmanager.secretAccessor"
  member = "serviceAccount:${local.datastream_service_agent_email}"

  # Ensure the secret exists before trying to grant access to it
  depends_on = [google_secret_manager_secret.postgresdb_password_secret]
}

# Grant the proxy VM's service account access to the DB password
resource "google_secret_manager_secret_iam_member" "proxy_secret_accessor" {
  project   = google_secret_manager_secret.postgresdb_password_secret.project
  secret_id = google_secret_manager_secret.postgresdb_password_secret.secret_id

  role = "roles/secretmanager.secretAccessor"
  # The default GCE service account email is formatted as PROJECT_NUMBER-compute@developer.gserviceaccount.com
  member = "serviceAccount:${data.google_project.project.number}-compute@developer.gserviceaccount.com"

  depends_on = [google_secret_manager_secret.postgresdb_password_secret]
}
