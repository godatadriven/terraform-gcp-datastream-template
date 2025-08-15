resource "random_string" "db_instance_suffix" {
  length  = 6
  special = false
  upper   = false
}