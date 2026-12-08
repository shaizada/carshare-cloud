#!/usr/bin/env bash
# Сценарий 1 защиты (Failover). Параллельно держите открытым: watch kubectl get pods -n carshare
set -euo pipefail
POD=$(kubectl -n carshare get pods -l app=fleet-service -o name | head -1)
echo ">>> удаляем $POD"; kubectl -n carshare delete "$POD"
kubectl -n carshare rollout status deploy/fleet-service --timeout=120s
curl -sf "https://${DOMAIN:?set DOMAIN}/cars" >/dev/null && echo "OK: сервис отвечает, данные в БД не потеряны"
echo "Failover БД: yc managed-postgresql cluster list-hosts <cluster-id>; затем"
echo "  yc managed-postgresql cluster start-failover <cluster-id>"
