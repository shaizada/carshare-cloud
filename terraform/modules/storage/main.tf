# Доступ — приватный (ACL private); клиенты загружают файлы только по Presigned URL.
resource "yandex_storage_bucket" "raw" {
  bucket        = "${var.prefix}-raw-uploads-${var.suffix}"
  acl           = "private"
  force_destroy = var.force_destroy

  lifecycle_rule {
    id      = "tmp-expire-7d"
    enabled = true
    prefix  = "tmp/"
    expiration {
      days = 7
    }
  }
  lifecycle_rule {
    id      = "to-cold-30d"
    enabled = true
    prefix  = "inspections/"
    transition {
      days          = 30
      storage_class = "COLD"
    }
  }
  cors_rule {
    allowed_methods = ["PUT", "GET"]
    allowed_origins = ["*"]
    allowed_headers = ["*"]
    max_age_seconds = 3600
  }
}

resource "yandex_storage_bucket" "processed" {
  bucket        = "${var.prefix}-processed-data-${var.suffix}"
  acl           = "private"
  force_destroy = var.force_destroy

  lifecycle_rule {
    id      = "to-cold-30d"
    enabled = true
    transition {
      days          = 30
      storage_class = "COLD"
    }
  }
}
