variable "domain" { type = string }
variable "dns_zone_id" {
  description = "ID зоны Cloud DNS, где размещён домен (для DNS-проверки Let's Encrypt)"
  type        = string
}
variable "alb_ip" { type = string }

resource "yandex_cm_certificate" "this" {
  name    = replace(var.domain, ".", "-")
  domains = [var.domain]
  managed {
    challenge_type = "DNS_CNAME"
  }
}

resource "yandex_dns_recordset" "challenge" {
  zone_id = var.dns_zone_id
  name    = yandex_cm_certificate.this.challenges[0].dns_name
  type    = yandex_cm_certificate.this.challenges[0].dns_type
  ttl     = 60
  data    = [yandex_cm_certificate.this.challenges[0].dns_value]
}

resource "yandex_dns_recordset" "app" {
  zone_id = var.dns_zone_id
  name    = "${var.domain}."
  type    = "A"
  ttl     = 300
  data    = [var.alb_ip]
}

output "certificate_id" { value = yandex_cm_certificate.this.id }
