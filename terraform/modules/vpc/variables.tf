variable "prefix" { type = string }
variable "public_subnets" {
  description = "zone => CIDR"
  type        = map(string)
}
variable "private_subnets" {
  description = "zone => CIDR"
  type        = map(string)
}
variable "api_allowed_cidrs" {
  description = "Кому разрешён доступ к API-серверу Kubernetes (CI/CD, администраторы)"
  type        = list(string)
}
