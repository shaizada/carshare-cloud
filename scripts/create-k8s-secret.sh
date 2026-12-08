#!/usr/bin/env bash
# Создаёт Secret/ConfigMap-значения в кластере из Lockbox и Terraform outputs (пароли не лежат в git).
set -euo pipefail
ENV=${1:?usage: create-k8s-secret.sh dev|prod}
cd "$(dirname "$0")/../terraform/environments/$ENV"
DB_HOST=$(terraform output -raw db_host); RAW_BUCKET=$(terraform output -raw raw_bucket)
LOCKBOX_ID=$(terraform output -raw lockbox_secret_id)
get() { yc lockbox payload get "$LOCKBOX_ID" --format json | jq -r ".entries[] | select(.key==\"$1\") | .text_value"; }
kubectl create namespace carshare --dry-run=client -o yaml | kubectl apply -f -
kubectl -n carshare create secret generic carshare-secrets \
  --from-literal=DB_HOST="$DB_HOST" --from-literal=RAW_BUCKET="$RAW_BUCKET" \
  --from-literal=DB_PASSWORD="$(get DB_PASSWORD)" \
  --from-literal=S3_ACCESS_KEY="$(get S3_ACCESS_KEY)" --from-literal=S3_SECRET_KEY="$(get S3_SECRET_KEY)" \
  --dry-run=client -o yaml | kubectl apply -f -
