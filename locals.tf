# Data source to get project details (if not already defined elsewhere)
data "google_project" "project" {
  project_id = var.project_id
}

# Local variable for the service agent email (if not already defined elsewhere)
locals {
  datastream_service_agent_email = "service-${data.google_project.project.number}@gcp-sa-datastream.iam.gserviceaccount.com"
}
