resource "yandex_vpc_network" "this" {
  name = "${var.prefix}-vpc"
}

# NAT Gateway: выход в интернет для приватных подсетей (без публичных IP у узлов и БД)
resource "yandex_vpc_gateway" "nat" {
  name = "${var.prefix}-nat"
  shared_egress_gateway {}
}

resource "yandex_vpc_route_table" "private" {
  name       = "${var.prefix}-private-rt"
  network_id = yandex_vpc_network.this.id
  static_route {
    destination_prefix = "0.0.0.0/0"
    gateway_id         = yandex_vpc_gateway.nat.id
  }
}

resource "yandex_vpc_subnet" "public" {
  for_each       = var.public_subnets
  name           = "${var.prefix}-public-subnet-${substr(each.key, -1, 1)}"
  zone           = each.key
  network_id     = yandex_vpc_network.this.id
  v4_cidr_blocks = [each.value]
}

resource "yandex_vpc_subnet" "private" {
  for_each       = var.private_subnets
  name           = "${var.prefix}-private-subnet-${substr(each.key, -1, 1)}"
  zone           = each.key
  network_id     = yandex_vpc_network.this.id
  v4_cidr_blocks = [each.value]
  route_table_id = yandex_vpc_route_table.private.id
}

# Статический внешний IP для Application Load Balancer
resource "yandex_vpc_address" "alb" {
  name = "${var.prefix}-alb-ip"
  external_ipv4_address {
    zone_id = keys(var.public_subnets)[0]
  }
}

# ---------------- Security Groups ----------------
resource "yandex_vpc_security_group" "alb" {
  name       = "${var.prefix}-sg-alb"
  network_id = yandex_vpc_network.this.id

  ingress {
    description    = "HTTP"
    protocol       = "TCP"
    port           = 80
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    description    = "HTTPS"
    protocol       = "TCP"
    port           = 443
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    description       = "ALB health checks"
    protocol          = "TCP"
    from_port         = 0
    to_port           = 65535
    predefined_target = "loadbalancer_healthchecks"
  }
  egress {
    description    = "to backends"
    protocol       = "ANY"
    from_port      = 0
    to_port        = 65535
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "yandex_vpc_security_group" "k8s_nodes" {
  name       = "${var.prefix}-sg-k8s-nodes"
  network_id = yandex_vpc_network.this.id

  ingress {
    description       = "inside cluster"
    protocol          = "ANY"
    from_port         = 0
    to_port           = 65535
    predefined_target = "self_security_group"
  }
  ingress {
    description       = "NodePorts only from ALB"
    protocol          = "TCP"
    from_port         = 30000
    to_port           = 32767
    security_group_id = yandex_vpc_security_group.alb.id
  }
  ingress {
    description       = "ALB health checks"
    protocol          = "TCP"
    from_port         = 0
    to_port           = 65535
    predefined_target = "loadbalancer_healthchecks"
  }
  egress {
    description    = "egress via NAT"
    protocol       = "ANY"
    from_port      = 0
    to_port        = 65535
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "yandex_vpc_security_group" "k8s_master" {
  name       = "${var.prefix}-sg-k8s-master"
  network_id = yandex_vpc_network.this.id

  ingress {
    description    = "Kubernetes API"
    protocol       = "TCP"
    from_port      = 443
    to_port        = 6443
    v4_cidr_blocks = var.api_allowed_cidrs
  }
  ingress {
    description       = "from nodes"
    protocol          = "ANY"
    from_port         = 0
    to_port           = 65535
    security_group_id = yandex_vpc_security_group.k8s_nodes.id
  }
  egress {
    description    = "to nodes"
    protocol       = "ANY"
    from_port      = 0
    to_port        = 65535
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "yandex_vpc_security_group" "functions" {
  name       = "${var.prefix}-sg-functions"
  network_id = yandex_vpc_network.this.id
  egress {
    description    = "egress"
    protocol       = "ANY"
    from_port      = 0
    to_port        = 65535
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "yandex_vpc_security_group" "db" {
  name       = "${var.prefix}-sg-db"
  network_id = yandex_vpc_network.this.id

  ingress {
    description       = "PostgreSQL from K8s nodes"
    protocol          = "TCP"
    from_port         = 5432
    to_port           = 6432
    security_group_id = yandex_vpc_security_group.k8s_nodes.id
  }
  ingress {
    description    = "PostgreSQL from Cloud Functions (подключаются из приватных подсетей сети)"
    protocol       = "TCP"
    from_port      = 5432
    to_port        = 6432
    v4_cidr_blocks = values(var.private_subnets)
  }
  egress {
    description    = "egress"
    protocol       = "ANY"
    from_port      = 0
    to_port        = 65535
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}
