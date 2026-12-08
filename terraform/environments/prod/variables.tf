variable "cloud_id" { type = string }
variable "folder_id" { type = string }
variable "project" {
  type    = string
  default = "carshare"
}
variable "env" {
  type    = string
  default = "prod"
}
variable "default_zone" {
  type    = string
  default = "ru-central1-a"
}
variable "bucket_suffix" {
  description = "Уникальный суффикс имён бакетов (имена глобально уникальны)"
  type        = string
}
variable "domain" {
  type = string
}
variable "dns_zone_id" {
  type = string
}
variable "api_allowed_cidrs" {
  type    = list(string)
  default = ["0.0.0.0/0"] # для защиты ограничьте своим IP / диапазонами CI
}
variable "function_zip" {
  type    = string
  default = "../../../functions/vision-inspection/function.zip"
}

# ---- Параметры окружения (dev: минимальная конфигурация) ----
variable "public_subnets" {
  type = map(string)
  default = {
    "ru-central1-a" = "10.20.1.0/24"
    "ru-central1-b" = "10.20.2.0/24"
  }
}
variable "private_subnets" {
  type = map(string)
  default = {
    "ru-central1-a" = "10.20.11.0/24"
    "ru-central1-b" = "10.20.12.0/24"
    "ru-central1-d" = "10.20.13.0/24"
  }
}
variable "master_zones" {
  type    = list(string)
  default = ["ru-central1-a", "ru-central1-b", "ru-central1-d"] # regional master (отказоустойчивость)
}
variable "node_zones" {
  type    = list(string)
  default = ["ru-central1-a", "ru-central1-b"]
}
variable "node_cores" {
  type    = number
  default = 2
}
variable "node_memory" {
  type    = number
  default = 8
}
variable "node_min" {
  type    = number
  default = 2
}
variable "node_max" {
  type    = number
  default = 6
}
variable "db_zones" {
  type    = list(string)
  default = ["ru-central1-a", "ru-central1-b"] # Master + Replica в разных зонах -> автоматический Failover
}
variable "db_preset" {
  type    = string
  default = "s2.micro"
}
variable "db_disk_size" {
  type    = number
  default = 50
}
