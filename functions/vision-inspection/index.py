"""Cloud Function: фото осмотра авто загружено в raw-uploads -> Yandex Vision API -> результат в БД и processed-data.

Ключ объекта: inspections/{car_id}/{booking_id}/{before|after}.jpg
Vision: TEXT_DETECTION (госномер) + CLASSIFICATION model=quality (пригодность фото).
needs_review=true, если номер на фото не совпал с номером авто или фото низкого качества.
ВАЖНО: Vision API не умеет находить повреждения кузова; сравнение "до/после" строится на проверках
номера и качества, а спорные случаи уходят на ручной осмотр (needs_review).
"""
import base64
import json
import os
import re
import urllib.request

import boto3
import psycopg2

VISION_URL = "https://vision.api.cloud.yandex.net/vision/v1/batchAnalyze"
KEY_RE = re.compile(r"^inspections/(\d+)/(\d+)/(before|after)\.jpg$")


def log(level, message, **extra):
    print(json.dumps({"level": level, "service": "vision-inspection", "message": message, **extra}))


def s3():
    return boto3.client(
        "s3", endpoint_url="https://storage.yandexcloud.net", region_name="ru-central1",
        aws_access_key_id=os.environ["S3_ACCESS_KEY"], aws_secret_access_key=os.environ["S3_SECRET_KEY"])


def vision(image_bytes, token):
    body = {
        "folderId": os.environ["FOLDER_ID"],
        "analyze_specs": [{
            "content": base64.b64encode(image_bytes).decode(),
            "features": [
                {"type": "TEXT_DETECTION", "text_detection_config": {"language_codes": ["*"]}},
                {"type": "CLASSIFICATION", "classification_config": {"model": "quality"}},
            ],
        }],
    }
    req = urllib.request.Request(
        VISION_URL, data=json.dumps(body).encode(),
        headers={"Authorization": f"Bearer {token}", "Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=20) as resp:
        return json.load(resp)


def extract(result):
    """Достаёт распознанный текст и оценки качества из ответа Vision."""
    words, quality = [], {}
    for res in result["results"][0]["results"]:
        for page in res.get("textDetection", {}).get("pages", []):
            for block in page.get("blocks", []):
                for line in block.get("lines", []):
                    words += [w["text"] for w in line.get("words", [])]
        for prop in res.get("classification", {}).get("properties", []):
            quality[prop["name"]] = prop["probability"]
    return " ".join(words), quality


def normalize(text):
    return re.sub(r"[^A-Z0-9]", "", text.upper())


def is_quality_ok(quality):
    # Названия классов модели quality проверьте по реальному ответу API и при необходимости поправьте.
    bad = max((p for n, p in quality.items() if "low" in n.lower() or "bad" in n.lower()), default=0.0)
    return bad < 0.5


def db():
    return psycopg2.connect(
        host=os.environ["DB_HOST"], port=os.getenv("DB_PORT", "6432"), dbname=os.getenv("DB_NAME", "carshare"),
        user=os.getenv("DB_USER", "carshare"), password=os.environ["DB_PASSWORD"], sslmode="require",
        connect_timeout=5)


def handler(event, context):
    token = context.token["access_token"]
    for msg in event.get("messages", []):
        bucket, key = msg["details"]["bucket_id"], msg["details"]["object_id"]
        m = KEY_RE.match(key)
        if not m:
            log("WARNING", "skip object with unexpected key", key=key)
            continue
        car_id, booking_id, phase = int(m[1]), int(m[2]), m[3]
        try:
            image = s3().get_object(Bucket=bucket, Key=key)["Body"].read()
            text, quality = extract(vision(image, token))
            conn = db()
            with conn, conn.cursor() as cur:
                cur.execute("SELECT plate FROM cars WHERE id=%s", (car_id,))
                row = cur.fetchone()
                plate = row[0] if row else None
                match = bool(plate) and normalize(plate) in normalize(text)
                q_ok = is_quality_ok(quality)
                review = (not match) or (not q_ok)
                raw = {"text": text, "quality": quality}
                cur.execute(
                    "INSERT INTO inspections(car_id,booking_id,phase,object_key,plate_text,plate_match,"
                    "quality_ok,needs_review,raw) VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s)",
                    (car_id, booking_id, phase, key, plate, match, q_ok, review, json.dumps(raw)))
            conn.close()
            s3().put_object(Bucket=os.environ["PROCESSED_BUCKET"], Key=key.replace(".jpg", ".json"),
                            Body=json.dumps({"plate_match": match, "quality_ok": q_ok, **raw}).encode())
            log("INFO", "inspection processed", key=key, needs_review=review)
        except Exception as exc:  # noqa: BLE001 - любая ошибка должна попасть в Cloud Logging как ERROR
            log("ERROR", f"inspection failed: {exc}", key=key)
            raise
    return {"statusCode": 200}
