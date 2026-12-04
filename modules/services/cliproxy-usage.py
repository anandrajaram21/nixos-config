"""CLIProxyAPI usage collector.

Subscribes to CLIProxyAPI's `usage` channel over its Redis-protocol port,
stores one row per request in SQLite, and serves aggregates to the
management panel under PATH_PREFIX. Requests must carry the management key
as a bearer token.
"""

import hmac
import json
import os
import signal
import socket
import sqlite3
import sys
import threading
import time
from datetime import datetime
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlsplit

UPSTREAM_HOST = os.environ.get("CLIPROXY_HOST", "127.0.0.1")
UPSTREAM_PORT = int(os.environ.get("CLIPROXY_PORT", "8317"))
LISTEN_HOST = os.environ.get("LISTEN_HOST", "127.0.0.1")
LISTEN_PORT = int(os.environ.get("LISTEN_PORT", "8318"))
DB_PATH = os.environ.get("DB_PATH", "usage.sqlite3")
PATH_PREFIX = os.environ.get("PATH_PREFIX", "/usage-collector").rstrip("/")
RETENTION_DAYS = int(os.environ.get("RETENTION_DAYS", "400"))
KEY_FILE = os.environ.get("MANAGEMENT_KEY_FILE") or os.path.join(
    os.environ.get("CREDENTIALS_DIRECTORY", "."), "management-key"
)

MAX_RANGE_MS = 400 * 86400 * 1000
MAX_IMPORT_BYTES = 64 * 1024 * 1024
IMPORT_AUTH_TYPE = "import"
SCHEMA = """
CREATE TABLE IF NOT EXISTS requests (
  id INTEGER PRIMARY KEY,
  execution_id TEXT UNIQUE,
  ts INTEGER NOT NULL,
  provider TEXT NOT NULL,
  model TEXT NOT NULL,
  alias TEXT NOT NULL,
  auth_type TEXT NOT NULL,
  auth_index TEXT NOT NULL,
  session_id TEXT NOT NULL,
  user_agent TEXT NOT NULL,
  failed INTEGER NOT NULL,
  latency_ms INTEGER NOT NULL,
  uncached INTEGER NOT NULL,
  cache_read INTEGER NOT NULL,
  cache_write INTEGER NOT NULL,
  output INTEGER NOT NULL,
  reasoning INTEGER NOT NULL,
  unclassified INTEGER NOT NULL,
  total INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS requests_ts ON requests (ts);
"""


def log(*parts):
    print(*parts, file=sys.stderr, flush=True)


def read_key():
    with open(KEY_FILE, encoding="utf-8") as handle:
        return handle.read().strip()


def connect_db():
    db = sqlite3.connect(DB_PATH, timeout=30, check_same_thread=False)
    db.execute("PRAGMA journal_mode=WAL")
    db.execute("PRAGMA synchronous=NORMAL")
    return db


def as_int(value):
    try:
        return max(0, int(value or 0))
    except (TypeError, ValueError):
        return 0


def parse_timestamp_ms(value):
    if not isinstance(value, str) or not value:
        return int(time.time() * 1000)
    text = value.strip()
    if text.endswith("Z"):
        text = text[:-1] + "+00:00"
    # Go emits up to nanoseconds; fromisoformat accepts at most microseconds.
    if "." in text:
        head, _, rest = text.partition(".")
        digits = ""
        while rest and rest[0].isdigit():
            digits += rest[0]
            rest = rest[1:]
        text = f"{head}.{(digits + '000000')[:6]}{rest}"
    try:
        return int(datetime.fromisoformat(text).timestamp() * 1000)
    except ValueError:
        return int(time.time() * 1000)


def tokens_of(record):
    breakdown = record.get("token_breakdown") or {}
    inp = breakdown.get("input") or {}
    out = breakdown.get("output") or {}
    if breakdown.get("schema_version"):
        return {
            "uncached": as_int(inp.get("uncached_tokens")),
            "cache_read": as_int(inp.get("cache_read_tokens")),
            "cache_write": as_int(inp.get("cache_write_tokens")),
            "output": as_int(out.get("total_tokens")),
            "reasoning": as_int(out.get("reasoning_tokens")),
            "unclassified": as_int(breakdown.get("unclassified_tokens")),
            "total": as_int(breakdown.get("total_tokens")),
        }
    raw = record.get("tokens") or {}
    cache_read = as_int(raw.get("cache_read_tokens")) or as_int(raw.get("cached_tokens"))
    cache_write = as_int(raw.get("cache_creation_tokens"))
    output = as_int(raw.get("output_tokens"))
    uncached = max(0, as_int(raw.get("input_tokens")) - cache_read)
    return {
        "uncached": uncached,
        "cache_read": cache_read,
        "cache_write": cache_write,
        "output": output,
        "reasoning": as_int(raw.get("reasoning_tokens")),
        "unclassified": 0,
        "total": as_int(raw.get("total_tokens")) or uncached + cache_read + cache_write + output,
    }


def store(db, payload):
    try:
        record = json.loads(payload)
    except (ValueError, UnicodeDecodeError):
        return False
    if not isinstance(record, dict) or "model" not in record:
        return False
    tokens = tokens_of(record)
    db.execute(
        """INSERT OR IGNORE INTO requests (execution_id, ts, provider, model, alias,
        auth_type, auth_index, session_id, user_agent, failed, latency_ms, uncached,
        cache_read, cache_write, output, reasoning, unclassified, total)
        VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)""",
        (
            record.get("execution_id") or record.get("request_id") or None,
            parse_timestamp_ms(record.get("timestamp")),
            str(record.get("provider") or "unknown"),
            str(record.get("response_model") or record.get("model") or "unknown"),
            str(record.get("alias") or ""),
            str(record.get("auth_type") or ""),
            str(record.get("auth_index") or ""),
            str(record.get("session_id") or ""),
            str(record.get("user_agent") or "")[:200],
            1 if record.get("failed") else 0,
            as_int(record.get("latency_ms")),
            tokens["uncached"],
            tokens["cache_read"],
            tokens["cache_write"],
            tokens["output"],
            tokens["reasoning"],
            tokens["unclassified"],
            tokens["total"],
        ),
    )
    return True


class RespConnection:
    def __init__(self, key):
        self.sock = socket.create_connection((UPSTREAM_HOST, UPSTREAM_PORT), timeout=15)
        self.sock.setsockopt(socket.SOL_SOCKET, socket.SO_KEEPALIVE, 1)
        self.reader = self.sock.makefile("rb")
        self.send("AUTH", key)
        reply = self.read()
        if reply != "OK":
            raise PermissionError(f"AUTH rejected: {reply}")

    def send(self, *args):
        parts = [f"*{len(args)}\r\n".encode()]
        for arg in args:
            data = arg.encode() if isinstance(arg, str) else arg
            parts.append(f"${len(data)}\r\n".encode() + data + b"\r\n")
        self.sock.sendall(b"".join(parts))

    def read(self):
        line = self.reader.readline()
        if not line:
            raise ConnectionError("connection closed")
        kind, body = line[:1], line[1:-2]
        if kind == b"+":
            return body.decode()
        if kind == b"-":
            raise RuntimeError(body.decode())
        if kind == b":":
            return int(body)
        if kind == b"$":
            size = int(body)
            if size < 0:
                return None
            data = self.reader.read(size + 2)
            return data[:-2]
        if kind == b"*":
            size = int(body)
            return None if size < 0 else [self.read() for _ in range(size)]
        raise ValueError(f"unexpected RESP reply {line!r}")

    def close(self):
        try:
            self.sock.close()
        except OSError:
            pass


def drain_backlog(db, key):
    conn = RespConnection(key)
    stored = 0
    try:
        while True:
            conn.send("LPOP", "usage", "500")
            items = conn.read() or []
            for item in items:
                stored += store(db, item)
            db.commit()
            if len(items) < 500:
                return stored
    finally:
        conn.close()


def subscribe_forever(stop):
    db = connect_db()
    backoff = 2
    while not stop.is_set():
        conn = None
        try:
            key = read_key()
            conn = RespConnection(key)
            conn.send("SUBSCRIBE", "usage")
            conn.read()
            conn.sock.settimeout(None)
            # Subscribed first, so nothing published from here on is queued; then drain what was.
            drained = drain_backlog(db, key)
            log(f"subscribed to usage channel, drained {drained} queued records")
            backoff = 2
            while not stop.is_set():
                message = conn.read()
                if isinstance(message, list) and len(message) == 3 and message[0] == b"message":
                    if store(db, message[2]):
                        db.commit()
        except PermissionError as exc:
            log(f"{exc}; retrying in 60s")
            stop.wait(60)
        except Exception as exc:  # noqa: BLE001 - keep the subscriber alive
            log(f"usage subscription failed: {exc!r}; retrying in {backoff}s")
            stop.wait(backoff)
            backoff = min(backoff * 2, 60)
        finally:
            if conn:
                conn.close()


def prune_forever(stop):
    db = connect_db()
    while not stop.wait(3600):
        cutoff = int((time.time() - RETENTION_DAYS * 86400) * 1000)
        db.execute("DELETE FROM requests WHERE ts < ?", (cutoff,))
        db.commit()


TOKEN_SUMS = """COUNT(*) AS requests, SUM(failed) AS failed, SUM(uncached) AS uncached,
SUM(cache_read) AS cache_read, SUM(cache_write) AS cache_write, SUM(output) AS output,
SUM(reasoning) AS reasoning, SUM(unclassified) AS unclassified, SUM(total) AS total"""
TOKEN_FIELDS = [
    "requests",
    "failed",
    "uncached",
    "cache_read",
    "cache_write",
    "output",
    "reasoning",
    "unclassified",
    "total",
]


def summary(db, params):
    now_ms = int(time.time() * 1000)
    to_ms = as_int(params.get("to")) or now_ms
    from_ms = as_int(params.get("from")) or to_ms - 86400 * 1000
    from_ms = max(from_ms, to_ms - MAX_RANGE_MS)
    bucket = "day" if params.get("bucket") == "day" else "hour"
    try:
        tz_ms = max(-1440, min(1440, int(params.get("tz") or 0))) * 60000
    except ValueError:
        tz_ms = 0
    size_ms = 86400000 if bucket == "day" else 3600000
    where = "ts >= ? AND ts < ?"
    args = [from_ms, to_ms]
    provider = params.get("provider")
    if provider:
        where += " AND provider = ?"
        args.append(provider)

    bucket_expr = f"((ts + {tz_ms}) / {size_ms}) * {size_ms} - {tz_ms}"
    series = [
        dict(zip(["t", "provider", "model", *TOKEN_FIELDS], row))
        for row in db.execute(
            f"""SELECT {bucket_expr} AS t, provider, model, {TOKEN_SUMS} FROM requests
            WHERE {where} GROUP BY t, provider, model ORDER BY t""",
            args,
        )
    ]
    sessions = {
        row[0]: row[1]
        for row in db.execute(
            f"""SELECT provider, COUNT(DISTINCT session_id) FROM requests
            WHERE {where} AND session_id != '' GROUP BY provider""",
            args,
        )
    }
    model_sessions = [
        {"provider": row[0], "model": row[1], "sessions": row[2]}
        for row in db.execute(
            f"""SELECT provider, model, COUNT(DISTINCT session_id) FROM requests
            WHERE {where} AND session_id != '' GROUP BY provider, model""",
            args,
        )
    ]
    total_sessions = db.execute(
        f"SELECT COUNT(DISTINCT session_id) FROM requests WHERE {where} AND session_id != ''",
        args,
    ).fetchone()[0]
    providers = [
        row[0]
        for row in db.execute(
            "SELECT DISTINCT provider FROM requests WHERE ts >= ? ORDER BY provider",
            (to_ms - MAX_RANGE_MS,),
        )
    ]
    return {
        "from": from_ms,
        "to": to_ms,
        "bucket": bucket,
        "bucket_ms": size_ms,
        "series": series,
        "sessions": {"total": total_sessions, "by_provider": sessions, "by_model": model_sessions},
        "providers": providers,
    }


def health(db):
    count, oldest, newest = db.execute("SELECT COUNT(*), MIN(ts), MAX(ts) FROM requests").fetchone()
    live_oldest = db.execute(
        "SELECT MIN(ts) FROM requests WHERE auth_type != ?", (IMPORT_AUTH_TYPE,)
    ).fetchone()[0]
    return {
        "ok": True,
        "records": count,
        "oldest": oldest,
        "newest": newest,
        "live_oldest": live_oldest,
    }


def import_rows(db, body):
    """Stores usage recorded elsewhere (for example a client's own history). Ids make it idempotent."""
    rows = body.get("rows") if isinstance(body, dict) else None
    if not isinstance(rows, list):
        raise ValueError("expected {\"rows\": [...]}")
    source = str(body.get("source") or "import")[:64]
    stored = 0
    for row in rows:
        if not isinstance(row, dict) or not row.get("id") or not row.get("ts"):
            continue
        uncached = as_int(row.get("uncached"))
        cache_read = as_int(row.get("cache_read"))
        cache_write = as_int(row.get("cache_write"))
        output = as_int(row.get("output"))
        cursor = db.execute(
            """INSERT OR IGNORE INTO requests (execution_id, ts, provider, model, alias,
            auth_type, auth_index, session_id, user_agent, failed, latency_ms, uncached,
            cache_read, cache_write, output, reasoning, unclassified, total)
            VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)""",
            (
                f"{source}:{row['id']}"[:300],
                as_int(row.get("ts")),
                str(row.get("provider") or "unknown")[:64],
                str(row.get("model") or "unknown")[:200],
                str(row.get("model") or "")[:200],
                IMPORT_AUTH_TYPE,
                "",
                str(row.get("session_id") or "")[:200],
                source,
                0,
                0,
                uncached,
                cache_read,
                cache_write,
                output,
                as_int(row.get("reasoning")),
                0,
                as_int(row.get("total")) or uncached + cache_read + cache_write + output,
            ),
        )
        stored += cursor.rowcount
    db.commit()
    return {"received": len(rows), "stored": stored}


class Handler(BaseHTTPRequestHandler):
    server_version = "cliproxy-usage"
    db_local = threading.local()

    def log_message(self, fmt, *args):
        pass

    def db(self):
        db = getattr(self.db_local, "db", None)
        if db is None:
            db = connect_db()
            self.db_local.db = db
        return db

    def reply(self, status, body):
        data = json.dumps(body, separators=(",", ":")).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def authorized(self):
        header = self.headers.get("Authorization", "")
        if not header.startswith("Bearer "):
            return False
        try:
            key = read_key()
        except OSError:
            return False
        return bool(key) and hmac.compare_digest(header[7:].strip().encode(), key.encode())

    def do_GET(self):  # noqa: N802 - http.server API
        url = urlsplit(self.path)
        if not url.path.startswith(PATH_PREFIX + "/"):
            return self.reply(404, {"error": "not found"})
        route = url.path[len(PATH_PREFIX):]
        if not self.authorized():
            return self.reply(401, {"error": "unauthorized"})
        params = {k: v[-1] for k, v in parse_qs(url.query).items()}
        try:
            if route == "/v1/health":
                return self.reply(200, health(self.db()))
            if route == "/v1/summary":
                return self.reply(200, summary(self.db(), params))
        except sqlite3.Error as exc:
            return self.reply(500, {"error": str(exc)})
        return self.reply(404, {"error": "not found"})

    def do_POST(self):  # noqa: N802 - http.server API
        url = urlsplit(self.path)
        if url.path != PATH_PREFIX + "/v1/import":
            return self.reply(404, {"error": "not found"})
        if not self.authorized():
            return self.reply(401, {"error": "unauthorized"})
        length = as_int(self.headers.get("Content-Length"))
        if length <= 0 or length > MAX_IMPORT_BYTES:
            return self.reply(413, {"error": "body missing or too large"})
        try:
            body = json.loads(self.rfile.read(length))
            return self.reply(200, import_rows(self.db(), body))
        except (ValueError, UnicodeDecodeError) as exc:
            return self.reply(400, {"error": str(exc)})
        except sqlite3.Error as exc:
            return self.reply(500, {"error": str(exc)})


def main():
    db = connect_db()
    db.executescript(SCHEMA)
    db.commit()
    db.close()

    stop = threading.Event()
    threading.Thread(target=subscribe_forever, args=(stop,), daemon=True).start()
    threading.Thread(target=prune_forever, args=(stop,), daemon=True).start()

    server = ThreadingHTTPServer((LISTEN_HOST, LISTEN_PORT), Handler)
    server.daemon_threads = True

    def shutdown(*_):
        stop.set()
        threading.Thread(target=server.shutdown, daemon=True).start()

    signal.signal(signal.SIGTERM, shutdown)
    signal.signal(signal.SIGINT, shutdown)
    log(f"serving on {LISTEN_HOST}:{LISTEN_PORT}{PATH_PREFIX}")
    server.serve_forever()


if __name__ == "__main__":
    main()
