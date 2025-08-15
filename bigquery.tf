# BigQuery Target Dataset
resource "google_bigquery_dataset" "datastream_target" {
  project                    = var.project_id
  dataset_id                 = "datastream_target"
  friendly_name              = "Datastream Target"
  description                = "Target dataset for Datastream"
  location                   = var.region
  delete_contents_on_destroy = true
}