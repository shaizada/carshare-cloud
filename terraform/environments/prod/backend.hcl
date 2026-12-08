bucket = "<TF_STATE_BUCKET>"
key    = "prod/terraform.tfstate"
region = "ru-central1"

endpoints = {
  s3 = "https://storage.yandexcloud.net"
}

skip_region_validation      = true
skip_credentials_validation = true
skip_requesting_account_id  = true
skip_s3_checksum            = true
# Ключи: переменные окружения AWS_ACCESS_KEY_ID / AWS_SECRET_ACCESS_KEY (ключ sa-terraform)
