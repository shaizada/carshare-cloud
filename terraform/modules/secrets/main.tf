resource "random_password" "db" {
  length  = 24
  special = false
}

resource "yandex_lockbox_secret" "this" {
  name = "${var.prefix}-secrets"
}

resource "yandex_lockbox_secret_version" "v1" {
  secret_id = yandex_lockbox_secret.this.id
  entries {
    key        = "DB_PASSWORD"
    text_value = random_password.db.result
  }
  entries {
    key        = "S3_ACCESS_KEY"
    text_value = var.app_access_key
  }
  entries {
    key        = "S3_SECRET_KEY"
    text_value = var.app_secret_key
  }
}
