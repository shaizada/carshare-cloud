terraform {
  required_version = ">= 1.6"
  required_providers {
    yandex = {
      source  = "yandex-cloud/yandex"
      version = ">= 0.120.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.5"
    }
  }
  # Состояние хранится в Object Storage; параметры — в backend.hcl: terraform init -backend-config=backend.hcl
  backend "s3" {}
}

provider "yandex" {
  cloud_id  = var.cloud_id
  folder_id = var.folder_id
  zone      = var.default_zone
}

locals {
  prefix = "${var.project}-${var.env}"
}

module "iam" {
  source    = "../../modules/iam"
  prefix    = local.prefix
  folder_id = var.folder_id
}

module "vpc" {
  source            = "../../modules/vpc"
  prefix            = local.prefix
  public_subnets    = var.public_subnets
  private_subnets   = var.private_subnets
  api_allowed_cidrs = var.api_allowed_cidrs
}

module "secrets" {
  source         = "../../modules/secrets"
  prefix         = local.prefix
  app_access_key = module.iam.app_access_key
  app_secret_key = module.iam.app_secret_key
}

module "storage" {
  source        = "../../modules/storage"
  prefix        = local.prefix
  suffix        = var.bucket_suffix
  force_destroy = var.env != "prod"
}

module "db" {
  source             = "../../modules/db"
  prefix             = local.prefix
  environment        = var.env
  network_id         = module.vpc.network_id
  security_group_ids = [module.vpc.sg_db]
  hosts              = [for z in var.db_zones : { zone = z, subnet_id = module.vpc.private_subnet_ids[z] }]
  preset             = var.db_preset
  disk_size          = var.db_disk_size
  password           = module.secrets.db_password
  deletion_protection = var.env == "prod"
}

module "registry" {
  source = "../../modules/registry"
  prefix = local.prefix
}

module "k8s" {
  source         = "../../modules/k8s"
  prefix         = local.prefix
  environment    = var.env
  k8s_version    = var.k8s_version
  network_id     = module.vpc.network_id
  master_subnets = { for z in var.master_zones : z => module.vpc.private_subnet_ids[z] }
  node_subnets   = { for z in var.node_zones : z => module.vpc.private_subnet_ids[z] }
  master_sa_id   = module.iam.sa_ids["sa-k8s-master"]
  nodes_sa_id    = module.iam.sa_ids["sa-k8s-nodes"]
  master_sg_ids  = [module.vpc.sg_k8s_master]
  node_sg_ids    = [module.vpc.sg_k8s_nodes]
  node_cores     = var.node_cores
  node_memory    = var.node_memory
  node_min       = var.node_min
  node_max       = var.node_max
}

module "cert" {
  source      = "../../modules/cert"
  domain      = var.domain
  dns_zone_id = var.dns_zone_id
  alb_ip      = module.vpc.alb_ip
}

module "functions" {
  source               = "../../modules/functions"
  prefix               = local.prefix
  folder_id            = var.folder_id
  sa_id                = module.iam.sa_ids["sa-functions"]
  network_id           = module.vpc.network_id
  zip_path             = var.function_zip
  raw_bucket           = module.storage.raw_bucket
  processed_bucket     = module.storage.processed_bucket
  db_host              = module.db.rw_host
  lockbox_secret_id    = module.secrets.secret_id
  lockbox_version_id   = module.secrets.version_id
  functions_access_key = module.iam.functions_access_key
  functions_secret_key = module.iam.functions_secret_key
}
