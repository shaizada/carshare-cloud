output "sa_ids" { value = { for k, v in yandex_iam_service_account.this : k => v.id } }
output "app_access_key" { value = yandex_iam_service_account_static_access_key.app.access_key }
output "app_secret_key" {
  value     = yandex_iam_service_account_static_access_key.app.secret_key
  sensitive = true
}
output "functions_access_key" { value = yandex_iam_service_account_static_access_key.functions.access_key }
output "functions_secret_key" {
  value     = yandex_iam_service_account_static_access_key.functions.secret_key
  sensitive = true
}
