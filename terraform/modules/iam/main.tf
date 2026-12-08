# Отдельный Service Account на каждую подсистему, роли — по принципу наименьших привилегий.
# sa-terraform создаётся один раз вручную (scripts/bootstrap.sh).
locals {
  accounts = {
    "sa-k8s-master" = ["k8s.clusters.agent", "vpc.publicAdmin", "load-balancer.admin"]
    "sa-k8s-nodes"  = ["container-registry.images.puller", "logging.writer", "monitoring.editor"]
    "sa-functions"  = ["functions.functionInvoker", "storage.editor", "ai.vision.user", "lockbox.payloadViewer", "vpc.user", "logging.writer"]
    "sa-alb"        = ["alb.editor", "vpc.publicAdmin", "certificate-manager.certificates.downloader", "compute.viewer"]
    "sa-cicd"       = ["container-registry.images.pusher", "k8s.cluster-api.editor", "k8s.viewer"]
    "sa-app"        = ["storage.uploader", "storage.viewer"]
  }
  bindings = merge([
    for sa, roles in local.accounts : { for r in roles : "${sa}:${r}" => { sa = sa, role = r } }
  ]...)
}

resource "yandex_iam_service_account" "this" {
  for_each = local.accounts
  name     = "${var.prefix}-${each.key}"
}

resource "yandex_resourcemanager_folder_iam_member" "this" {
  for_each  = local.bindings
  folder_id = var.folder_id
  role      = each.value.role
  member    = "serviceAccount:${yandex_iam_service_account.this[each.value.sa].id}"
}

# Статический ключ для приложения (presigned URL) и функции (чтение/запись в бакеты)
resource "yandex_iam_service_account_static_access_key" "app" {
  service_account_id = yandex_iam_service_account.this["sa-app"].id
}
resource "yandex_iam_service_account_static_access_key" "functions" {
  service_account_id = yandex_iam_service_account.this["sa-functions"].id
}
