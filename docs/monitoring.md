# Yandex Monitoring, Alerts и Cloud Logging

> Проверьте названия метрик в вашем облаке (Monitoring → Метрики): они зависят от версии компонентов.

## Дашборд «carshare-overview» (один дашборд, 6 виджетов)
| Виджет | Источник / идея запроса |
|---|---|
| CPU узлов K8s | сервис Managed Kubernetes, метрика загрузки CPU по узлам |
| RAM узлов K8s | то же, метрика использования памяти |
| RPS | ALB: количество запросов в секунду (по backend group) |
| HTTP 5xx | ALB: доля/число ответов 5xx |
| Метрики БД | Managed PostgreSQL: CPU хоста, число подключений, replication lag |
| Реплики HPA | число подов `fleet-service` (kube-state / Prometheus-метрики Monitoring) |

## Правила оповещения (минимум 2)
1. **CPU узла K8s > 80% в течение 3 минут** -> канал уведомлений (e-mail/Telegram).
2. **Доля HTTP 5xx на ALB > 5% за 5 минут** -> тот же канал.
3. (доп.) CPU хоста PostgreSQL > 80% за 5 минут.

## Cloud Logging
Контейнеры K8s: установить Fluent Bit (Marketplace «Fluent Bit with Cloud Logging Plugin»), группа логов `carshare`.
Cloud Functions: логи пишутся автоматически в группу `default` (наша функция печатает JSON с полем `level`).
Фильтр ошибок для демонстрации: `level = "ERROR"` (поле JSON-лога `level`).

## Budget Alert
Billing -> Бюджеты -> создать бюджет на учебном платёжном аккаунте (например 50% / 90% / 100% от лимита), уведомление на e-mail.
