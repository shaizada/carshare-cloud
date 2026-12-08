variable "prefix" { type = string }
variable "environment" { type = string }
variable "network_id" { type = string }
variable "k8s_version" {
  type    = string
  default = "1.30"
}
variable "master_subnets" {
  description = "zone => subnet_id (1 зона = zonal master, 3 зоны = regional master)"
  type        = map(string)
}
variable "node_subnets" {
  description = "zone => subnet_id (приватные подсети рабочих узлов)"
  type        = map(string)
}
variable "master_sa_id" { type = string }
variable "nodes_sa_id" { type = string }
variable "master_sg_ids" { type = list(string) }
variable "node_sg_ids" { type = list(string) }
variable "node_cores" { type = number }
variable "node_memory" { type = number }
variable "node_min" { type = number }
variable "node_max" { type = number }
