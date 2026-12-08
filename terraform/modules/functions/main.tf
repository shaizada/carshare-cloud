resource "yandex_lockbox_secret" "fn" {
  name = "${var.prefix}-fn-secrets"
}
resource "yandex_lockbox_secret_version" "fn" {
  secret_id = yandex_lockbox_secret.fn.id
  entries {
    key        = "S3_SECRET_KEY"
    text_value = var.functions_secret_key
  }
}

resource "yandex_function" "vision" {
  name               = "${var.prefix}-vision-inspection"
  runtime            = "python312"
  entrypoint         = "index.handler"
  memory             = 256
  execution_timeout  = 30
  service_account_id = var.sa_id
  user_hash          = filesha256(var.zip_path)

  content {
    zip_filename = var.zip_path
  }

  connectivity {
    network_id = var.network_id
  }

  environment = {
    FOLDER_ID        = var.folder_id
    DB_HOST          = var.db_host
    PROCESSED_BUCKET = var.processed_bucket
    S3_ACCESS_KEY    = var.functions_access_key
  }

  secrets {
    id                   = var.lockbox_secret_id
    version_id           = var.lockbox_version_id
    key                  = "DB_PASSWORD"
    environment_variable = "DB_PASSWORD"
  }
  secrets {
    id                   = yandex_lockbox_secret.fn.id
    version_id           = yandex_lockbox_secret_version.fn.id
    key                  = "S3_SECRET_KEY"
    environment_variable = "S3_SECRET_KEY"
  }
}

# Событие: загрузка *.jpg в raw-uploads/inspections/ -> запуск функции
resource "yandex_function_trigger" "on_upload" {
  name = "${var.prefix}-on-upload"
  object_storage {
    bucket_id    = var.raw_bucket
    create       = true
    prefix       = "inspections/"
    suffix       = ".jpg"
    batch_cutoff = "1"
    batch_size   = "1"
  }
  function {
    id                 = yandex_function.vision.id
    service_account_id = var.sa_id
  }
}
