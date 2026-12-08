variable "cloud_id" { type = string }
variable "folder_id" { type = string }
variable "project" {
  type    = string
  default = "carshare"
}
variable "env" {
  type    = string
  default = "dev"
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
    "ru-central1-a" = "10.10.1.0/24"
    "ru-central1-b" = "10.10.2.0/24"
  }
}
variable "private_subnets" {
  type = map(string)
  default = {
    "ru-central1-a" = "10.10.11.0/24"
    "ru-central1-b" = "10.10.12.0/24"
  }
}
variable "master_zones" {
  type    = list(string)
  default = ["ru-central1-a"] # zonal master
}
variable "node_zones" {
  type    = list(string)
  default = ["ru-central1-a"]
}
variable "node_cores" {
  type    = number
  default = 2
}
variable "node_memory" {
  type    = number
  default = 4
}
variable "node_min" {
  type    = number
  default = 1
}
variable "node_max" {
  type    = number
  default = 3
}
variable "db_zones" {
  type    = list(string)
  default = ["ru-central1-a"] # dev: один хост (экономия)
}
variable "db_preset" {
  type    = string
  default = "s2.micro"
}
variable "db_disk_size" {
  type    = number
  default = 20
}

variable "k8s_version" {
  type    = string
  default = "1.32"
}
