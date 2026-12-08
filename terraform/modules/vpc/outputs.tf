output "network_id" { value = yandex_vpc_network.this.id }
output "public_subnet_ids" { value = { for z, s in yandex_vpc_subnet.public : z => s.id } }
output "private_subnet_ids" { value = { for z, s in yandex_vpc_subnet.private : z => s.id } }
output "alb_ip" { value = yandex_vpc_address.alb.external_ipv4_address[0].address }
output "sg_alb" { value = yandex_vpc_security_group.alb.id }
output "sg_k8s_nodes" { value = yandex_vpc_security_group.k8s_nodes.id }
output "sg_k8s_master" { value = yandex_vpc_security_group.k8s_master.id }
output "sg_db" { value = yandex_vpc_security_group.db.id }
output "sg_functions" { value = yandex_vpc_security_group.functions.id }
