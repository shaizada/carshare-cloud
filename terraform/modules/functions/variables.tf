variable "prefix" { type = string }
variable "folder_id" { type = string }
variable "sa_id" { type = string }
variable "network_id" { type = string }
variable "zip_path" { type = string }
variable "raw_bucket" { type = string }
variable "processed_bucket" { type = string }
variable "db_host" { type = string }
variable "lockbox_secret_id" { type = string }
variable "lockbox_version_id" { type = string }
variable "functions_access_key" { type = string }
variable "functions_secret_key" {
  type      = string
  sensitive = true
}
