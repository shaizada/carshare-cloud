"""FinOps-модель: ежемесячная стоимость стенда (prod) для 100 / 1 000 / 10 000 активных пользователей.

ЦЕНЫ ниже — ориентировочные допущения в USD (без НДС). Перед защитой сверьте КАЖДУЮ строку с
калькулятором https://yandex.cloud/ru/prices и обновите словарь PRICES — таблица пересчитается.
Запуск: python finops/finops_model.py
"""
H = 730  # часов в месяце

PRICES = {  # USD
    "vcpu_h": 0.0095,          # Compute: 1 vCPU (100%) / час
    "ram_gb_h": 0.0025,        # Compute: 1 ГБ RAM / час
    "ssd_gb_month": 0.10,      # network-ssd, ГБ / месяц
    "pg_vcpu_h": 0.0154,       # Managed PostgreSQL: vCPU / час
    "pg_ram_gb_h": 0.0042,     # Managed PostgreSQL: ГБ RAM / час
    "k8s_master_regional_h": 0.03,   # допущение — уточнить в калькуляторе
    "alb_month_base": 20.0,    # допущение: ALB (фикс + LCU) — уточнить
    "nat_month": 3.0,          # допущение: NAT Gateway — уточнить
    "s3_gb_month": 0.02,       # Object Storage standard, ГБ / месяц
    "fn_million_calls": 0.5,   # допущение: Cloud Functions, 1 млн вызовов
    "vision_1k_images": 1.5,   # допущение: Vision API, 1000 изображений
    "logging_gb": 0.5,         # допущение: Cloud Logging, ГБ
}

TIERS = {
    #            users   nodes  node(vCPU,RAM)  db(vCPU,RAM,disk)  s3_GB  inspections/мес  logs_GB
    "100":    dict(nodes=2, node=(2, 8), db=(2, 8, 20),  s3=20,   inspections=200,    logs=2),
    "1000":   dict(nodes=3, node=(2, 8), db=(2, 8, 50),  s3=200,  inspections=2_000,  logs=10),
    "10000":  dict(nodes=6, node=(4, 16), db=(4, 16, 200), s3=2000, inspections=20_000, logs=60),
}


def monthly(t):
    p = PRICES
    nodes = t["nodes"] * ((t["node"][0] * p["vcpu_h"] + t["node"][1] * p["ram_gb_h"]) * H + 64 * p["ssd_gb_month"])
    master = p["k8s_master_regional_h"] * H
    db = 2 * (t["db"][0] * p["pg_vcpu_h"] + t["db"][1] * p["pg_ram_gb_h"]) * H + 2 * t["db"][2] * p["ssd_gb_month"]
    s3 = t["s3"] * p["s3_gb_month"]
    fn_vision = t["inspections"] / 1000 * p["vision_1k_images"] + t["inspections"] / 1e6 * p["fn_million_calls"]
    net = p["alb_month_base"] * (1 + t["nodes"] / 6) + p["nat_month"]
    logs = t["logs"] * p["logging_gb"]
    rows = {"K8s: рабочие узлы": nodes, "K8s: master (regional)": master, "PostgreSQL (Master+Replica)": db,
            "Object Storage": s3, "Functions + Vision API": fn_vision, "ALB + NAT": net, "Logging/Monitoring": logs}
    return rows


if __name__ == "__main__":
    res = {k: monthly(t) for k, t in TIERS.items()}
    names = list(next(iter(res.values())).keys())
    print("| Статья | 100 польз. | 1 000 польз. | 10 000 польз. |\n|---|---|---|---|")
    for n in names:
        print(f"| {n} | " + " | ".join(f"${res[k][n]:,.0f}" for k in res) + " |")
    print("| **ИТОГО / мес** | " + " | ".join(f"**${sum(res[k].values()):,.0f}**" for k in res) + " |")
