locals {
  regional = length(var.master_subnets) > 1
}

resource "yandex_kubernetes_cluster" "this" {
  name                     = "${var.prefix}-k8s"
  network_id               = var.network_id
  service_account_id       = var.master_sa_id
  node_service_account_id  = var.nodes_sa_id
  release_channel          = "REGULAR"
  network_policy_provider  = "CALICO"

  master {
    version            = var.k8s_version
    public_ip          = true # API нужен CI/CD; доступ ограничен security group (api_allowed_cidrs)
    security_group_ids = var.master_sg_ids

    dynamic "zonal" {
      for_each = local.regional ? [] : keys(var.master_subnets)
      content {
        zone      = zonal.value
        subnet_id = var.master_subnets[zonal.value]
      }
    }
    dynamic "regional" {
      for_each = local.regional ? [1] : []
      content {
        region = "ru-central1"
        dynamic "location" {
          for_each = var.master_subnets
          content {
            zone      = location.key
            subnet_id = location.value
          }
        }
      }
    }
  }
}

resource "yandex_kubernetes_node_group" "workers" {
  cluster_id = yandex_kubernetes_cluster.this.id
  name       = "${var.prefix}-workers"
  version    = var.k8s_version

  instance_template {
    platform_id = "standard-v3"
    resources {
      cores  = var.node_cores
      memory = var.node_memory
    }
    boot_disk {
      type = "network-ssd"
      size = 30
    }
    network_interface {
      subnet_ids         = values(var.node_subnets)
      nat                = false # рабочие узлы без публичных IP
      security_group_ids = var.node_sg_ids
    }
    container_runtime {
      type = "containerd"
    }
  }

  scale_policy {
    auto_scale {
      min     = var.node_min
      max     = var.node_max
      initial = var.node_min
    }
  }

  allocation_policy {
    dynamic "location" {
      for_each = var.node_subnets
      content {
        zone = location.key
      }
    }
  }

  deploy_policy {
    max_expansion   = 1
    max_unavailable = 1
  }
}
