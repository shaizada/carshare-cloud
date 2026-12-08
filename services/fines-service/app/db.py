import os

import psycopg2
import psycopg2.extras


def _connect():
    return psycopg2.connect(
        host=os.environ["DB_HOST"],
        port=os.getenv("DB_PORT", "6432"),
        dbname=os.getenv("DB_NAME", "carshare"),
        user=os.getenv("DB_USER", "carshare"),
        password=os.environ["DB_PASSWORD"],
        sslmode=os.getenv("DB_SSLMODE", "require"),
        connect_timeout=5,
    )


def run(sql, params=(), fetch="all"):
    """Execute SQL; fetch = 'all' | 'one' | None. Connection is opened lazily."""
    conn = _connect()
    try:
        with conn, conn.cursor(cursor_factory=psycopg2.extras.RealDictCursor) as cur:
            cur.execute(sql, params)
            if fetch is None or cur.description is None:
                return None
            return cur.fetchone() if fetch == "one" else cur.fetchall()
    finally:
        conn.close()
