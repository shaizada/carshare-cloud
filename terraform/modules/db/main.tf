resource "yandex_mdb_postgresql_cluster" "this" {
  name                = "${var.prefix}-pg"
  environment         = var.environment == "prod" ? "PRODUCTION" : "PRESTABLE"
  network_id          = var.network_id
  security_group_ids  = var.security_group_ids
  deletion_protection = var.deletion_protection

  config {
    version = "15"
    resources {
      resource_preset_id = var.preset
      disk_type_id       = "network-ssd"
      disk_size          = var.disk_size
    }
    # Расписание резервного копирования: ежедневно в 03:00 (UTC), хранение 7 дней
    backup_window_start {
      hours   = 3
      minutes = 0
    }
    backup_retain_period_days = 7
  }

  # Без публичных IP; при >=2 хостах Failover выполняется автоматически
  dynamic "host" {
    for_each = var.hosts
    content {
      zone             = host.value.zone
      subnet_id        = host.value.subnet_id
      assign_public_ip = false
    }
  }
}

resource "yandex_mdb_postgresql_user" "app" {
  cluster_id = yandex_mdb_postgresql_cluster.this.id
  name       = "carshare"
  password   = var.password
}

resource "yandex_mdb_postgresql_database" "app" {
  cluster_id = yandex_mdb_postgresql_cluster.this.id
  name       = "carshare"
  owner      = yandex_mdb_postgresql_user.app.name
}
