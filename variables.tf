variable "project_id" {
  description = "GCP Project ID"
  type        = string
}

variable "region" {
  description = "GCP Region"
  type        = string
  default     = "europe-west4"
}

variable "postgresdb_password" {
  description = "Password for the Cloud SQL user"
  type        = string
  sensitive   = true
}

variable "dpostgresdb_publication_name" {
  description = "The name of the PostgreSQL publication Datastream will use."
  type        = string
  default     = "cdc_publication"
  nullable    = false
}

variable "postgresdb_replication_slot_name" {
  description = "The name of the PostgreSQL logical replication slot Datastream will use."
  type        = string
  default     = "cdc_bq_replication_slot"
  nullable    = false
}

variable "postgresdb_gcs_replication_slot_name" {
  description = "The name of the PostgreSQL logical replication slot for the GCS stream."
  type        = string
  default     = "cdc_gcs_replication_slot"
  nullable    = false
}

variable "datastream_private_ip_range" {
  description = "A private IP range of at least /29 for Datastream to use for peering."
  type        = string
  default     = "10.3.0.0/29"
  nullable    = false
}
