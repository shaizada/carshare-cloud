output "cluster_id" { value = yandex_mdb_postgresql_cluster.this.id }
# Адрес, который всегда указывает на текущий master
output "rw_host" { value = "c-${yandex_mdb_postgresql_cluster.this.id}.rw.mdb.yandexcloud.net" }
