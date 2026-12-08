# Production-grade Cloud Infrastructure — Тема 9: Каршеринг / Аренда авто

Итоговый проект. Yandex Cloud, Terraform, Managed Kubernetes, Managed PostgreSQL, Object Storage, Cloud Functions, Vision API.

**Команда №__ | Роль 1 (Cloud Architect & IaC): ФИО | Роль 2 (Backend & Serverless): ФИО | Роль 3 (DevOps & SRE): ФИО**

## Состав
| Каталог | Содержимое | Роль |
|---|---|---|
| `terraform/modules` | vpc, iam, k8s, db, storage, secrets, registry, cert, functions | 1 |
| `terraform/environments/{dev,prod}` | изолированные окружения (state в Object Storage) | 1 |
| `finops/` | модель стоимости 100 / 1k / 10k пользователей | 1 |
| `services/` | fleet-service (Автопарк), booking-service (Бронирование), fines-service (Штрафы) + Dockerfile (multi-stage) | 2 |
| `functions/vision-inspection` | Cloud Function: фото осмотра -> Vision API -> БД | 2 |
| `k8s/` | Deployment, Service, ConfigMap, Secret (шаблон), HPA, Ingress, kustomization | 3 |
| `.github/workflows/ci-cd.yml` | Test&Lint -> Build&Push -> Deploy (Rolling Update) | 3 |
| `loadtest/`, `scripts/`, `docs/` | k6, failover-демо, мониторинг, декларация ИИ | 3 |

## Архитектура
Интернет -> **ALB (TLS, Certificate Manager)** -> Ingress -> 3 микросервиса в **K8s (приватные подсети, NAT)** -> **PostgreSQL Master+Replica (2 зоны)**.
Клиент получает **Presigned URL** (fleet-service) -> грузит фото в `raw-uploads` -> **триггер** -> Cloud Function -> **Vision API** -> результат в БД и `processed-data`.
Каждая подсистема использует свой Service Account (sa-k8s-nodes, sa-functions, sa-app, sa-alb, sa-cicd, sa-k8s-master; sa-terraform — единственный ручной аккаунт).

## Запуск (порядок)
```bash
# 0. Единственный ручной шаг: sa-terraform + бакет state
FOLDER_ID=... TF_STATE_BUCKET=carshare-tfstate-xyz ./scripts/bootstrap.sh   # выполнить выведенные export

# 1. Сборка функции и инфраструктура
./scripts/build-function.sh
cd terraform/environments/dev            # затем prod
cp terraform.tfvars.example terraform.tfvars   # заполнить
# в backend.hcl заменить <TF_STATE_BUCKET>
terraform init -backend-config=backend.hcl
terraform plan && terraform apply

# 2. Доступ к кластеру и ALB Ingress Controller (helm-чарт Yandex Cloud; ключ sa-alb)
yc managed-kubernetes cluster get-credentials --id $(terraform output -raw cluster_id) --external
#   установка yc-alb-ingress-controller: см. документацию "Установка Ingress-контроллера ALB"

# 3. Секреты и ingress из outputs (пароли не в git)
cd ../../..; ./scripts/create-k8s-secret.sh dev; ./scripts/render-ingress.sh dev

# 4. CI/CD: переменные репозитория YC_REGISTRY_ID, YC_CLUSTER_ID, YC_FOLDER_ID; секрет YC_SA_JSON_CREDENTIALS (ключ sa-cicd)
git push origin main     # test -> build&push (тег = SHA) -> rolling update
```
Fluent Bit для логов K8s и дашборд/алерты — см. `docs/monitoring.md`.

## Сценарии защиты
1. **Failover**: `DOMAIN=... ./scripts/failover-demo.sh` (удаление пода) / `yc managed-postgresql cluster start-failover <id>` (prod).
2. **Load test**: `k6 run -e BASE=https://<domain> loadtest/k6.js` + `kubectl get hpa -n carshare -w` + дашборд.
3. **IaC**: `terraform plan` / `terraform apply` в `environments/dev`.

## Проверка API
```bash
curl -X POST https://$D/cars -H 'content-type: application/json' -d '{"plate":"123ABC02","model":"Hyundai Accent","price_per_hour":1500}'
curl -X POST https://$D/bookings -H 'content-type: application/json' -d '{"car_id":1,"user_id":1,"hours":3}'
curl -X POST https://$D/cars/1/inspection-upload-url -H 'content-type: application/json' -d '{"booking_id":1,"phase":"before"}'
# PUT фото по полученному url -> через несколько секунд: GET /cars/1/inspections
```

## Известные ограничения (честно)
- Код и Terraform НЕ запускались в реальном облаке; перед защитой выполните `terraform validate/plan` и поправьте версии/имена ресурсов.
- Vision API не детектирует повреждения кузова: функция проверяет госномер и качество фото, спорное -> `needs_review`.
- Дашборд, алерты и Budget Alert настраиваются по `docs/monitoring.md` (проверьте, можно ли описать их в Terraform вашей версии провайдера).
- Цены в `finops/` — допущения; обновите по калькулятору.
