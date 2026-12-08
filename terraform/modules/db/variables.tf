variable "prefix" { type = string }
variable "environment" { type = string }
variable "network_id" { type = string }
variable "security_group_ids" { type = list(string) }
variable "hosts" {
  description = "Список хостов: первый — master, остальные — реплики (в разных зонах)"
  type        = list(object({ zone = string, subnet_id = string }))
}
variable "preset" { type = string }
variable "disk_size" { type = number }
variable "password" {
  type      = string
  sensitive = true
}
variable "deletion_protection" {
  type    = bool
  default = false
}
