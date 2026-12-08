#!/usr/bin/env bash
# ЕДИНСТВЕННЫЙ ручной шаг: сервисный аккаунт sa-terraform и бакет для tfstate (через yc CLI).
set -euo pipefail
FOLDER_ID=${FOLDER_ID:?set FOLDER_ID}; BUCKET=${TF_STATE_BUCKET:?set TF_STATE_BUCKET}
yc iam service-account create --name sa-terraform --folder-id "$FOLDER_ID"
SA_ID=$(yc iam service-account get sa-terraform --format json | jq -r .id)
yc resource-manager folder add-access-binding "$FOLDER_ID" --role admin --subject serviceAccount:"$SA_ID"
yc iam access-key create --service-account-name sa-terraform --format json > sa-terraform-s3-key.json
yc storage bucket create --name "$BUCKET" --folder-id "$FOLDER_ID"
echo "export AWS_ACCESS_KEY_ID=\$(jq -r .access_key.key_id sa-terraform-s3-key.json)"
echo "export AWS_SECRET_ACCESS_KEY=\$(jq -r .secret sa-terraform-s3-key.json)"
echo "export YC_STORAGE_ACCESS_KEY=\$AWS_ACCESS_KEY_ID YC_STORAGE_SECRET_KEY=\$AWS_SECRET_ACCESS_KEY"
echo "export YC_TOKEN=\$(yc iam create-token)   # или ключ sa-terraform"
