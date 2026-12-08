variable "prefix" { type = string }
resource "yandex_container_registry" "this" {
  name = "${var.prefix}-registry"
}
output "registry_id" { value = yandex_container_registry.this.id }
