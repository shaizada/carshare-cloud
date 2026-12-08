#!/usr/bin/env bash
# Подставляет значения из terraform outputs в k8s/ingress.yaml.
set -euo pipefail
ENV=${1:?usage: render-ingress.sh dev|prod}
ROOT=$(cd "$(dirname "$0")/.." && pwd); cd "$ROOT/terraform/environments/$ENV"
sed -i \
 -e "s|<PUBLIC_SUBNET_IDS>|$(terraform output -raw public_subnet_ids_csv)|" \
 -e "s|<ALB_SG_ID>|$(terraform output -raw alb_sg_id)|" \
 -e "s|<ALB_STATIC_IP>|$(terraform output -raw alb_ip)|" \
 -e "s|<DOMAIN>|$(terraform output -raw domain)|g" \
 -e "s|<CERT_ID>|$(terraform output -raw certificate_id)|" "$ROOT/k8s/ingress.yaml"
