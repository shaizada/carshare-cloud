output "db_password" {
  value     = random_password.db.result
  sensitive = true
}
output "secret_id" { value = yandex_lockbox_secret.this.id }
output "version_id" { value = yandex_lockbox_secret_version.v1.id }
