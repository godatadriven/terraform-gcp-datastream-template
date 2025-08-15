resource "google_storage_bucket" "sandbox_bucket" {
  name     = "${var.project_id}-bucket"
  location = var.region

  lifecycle_rule {
    condition {
      age = 3
    }
    action {
      type = "Delete"
    }
  }
}