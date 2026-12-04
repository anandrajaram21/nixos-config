#!/usr/bin/env python3
"""Copy T3 Code's usage history into the CLIProxyAPI usage collector.

T3 Code's Usage page reads two things on each machine:
- its transcript scan cache (usage-scan-cache-v*.json): one row per model response
  from Claude Code, Grok Build, Codex and Pi transcripts;
- its state database (statev2.sqlite): per-turn token usage of Antigravity threads.

This sends those rows to <url>/usage-collector/v1/import. Rows at or after the
collector's first live record are skipped, since the collector has those itself.
Running it again is safe: the collector ignores rows it already has.

    scripts/import-t3-usage.py --url https://cliproxy.example.com --dry-run
    CLIPROXY_MANAGEMENT_KEY=... scripts/import-t3-usage.py --url https://cliproxy.example.com
"""

import argparse
import getpass
import glob
import json
import os
import re
import sqlite3
import sys
import urllib.error
import urllib.request
from collections import Counter, defaultdict
from datetime import datetime

# T3 source name -> CLIProxyAPI provider name, so imported and live rows group together.
PROVIDERS = {"claude": "claude", "grok": "xai", "codex": "codex", "pi": "pi"}
BATCH = 2000


def scan_cache_rows(t3_dir):
    paths = glob.glob(os.path.join(t3_dir, "usage-scan-cache-v*.json"))
    if not paths:
        print(f"no usage-scan-cache-v*.json in {t3_dir}", file=sys.stderr)
        return []
    path = max(paths, key=lambda p: int(re.search(r"-v(\d+)\.json$", p).group(1)))
    with open(path, encoding="utf-8") as handle:
        cache = json.load(handle)
    models, sessions = cache.get("models") or [], cache.get("sessions") or []
    rows, seen = [], set()
    for file_entry in (cache.get("files") or {}).values():
        provider = PROVIDERS.get(file_entry.get("p"), file_entry.get("p") or "unknown")
        # Row layout: ts, model index, session index, input, cache read, cache write, output, reasoning, id, ...
        for r in file_entry.get("r") or []:
            if len(r) < 9 or r[8] in seen:
                continue
            seen.add(r[8])
            rows.append(
                {
                    "id": f"{provider}:{r[8]}",
                    "ts": int(r[0]),
                    "provider": provider,
                    "model": models[r[1]] if isinstance(r[1], int) and r[1] < len(models) else "unknown",
                    "session_id": sessions[r[2]] if isinstance(r[2], int) and r[2] < len(sessions) else "",
                    "uncached": r[3] or 0,
                    "cache_read": r[4] or 0,
                    "cache_write": r[5] or 0,
                    "output": r[6] or 0,
                    "reasoning": r[7] or 0,
                }
            )
    return rows


def iso_ms(value):
    try:
        return int(datetime.fromisoformat(value.replace("Z", "+00:00")).timestamp() * 1000)
    except (AttributeError, ValueError):
        return None


def antigravity_rows(t3_dir):
    path = os.path.join(t3_dir, "statev2.sqlite")
    if not os.path.exists(path):
        return []
    db = sqlite3.connect(f"file:{path}?mode=ro", uri=True)
    rows = []
    query = """SELECT t.provider_turn_id, t.thread_id, t.payload_json, r.payload_json
        FROM orchestration_v2_projection_provider_turns t
        LEFT JOIN orchestration_v2_projection_run_attempts ra ON ra.attempt_id = t.run_attempt_id
        LEFT JOIN orchestration_v2_projection_runs r ON r.run_id = ra.run_id
        WHERE t.provider_turn_id LIKE '%:provider:antigravity:%'"""
    for turn_id, thread_id, payload, run_payload in db.execute(query):
        turn = json.loads(payload)
        usage = turn.get("turnTokenUsage")
        ts = iso_ms(turn.get("completedAt")) or iso_ms(turn.get("startedAt"))
        if not usage or not ts:
            continue
        run_model = (json.loads(run_payload).get("modelSelection") or {}).get("model") if run_payload else None
        model = (usage.get("models") or [turn.get("model") or run_model or "unknown"])[0]
        cached = usage.get("cachedInputTokens") or 0
        rows.append(
            {
                "id": f"antigravity:{turn_id}",
                "ts": ts,
                "provider": "antigravity",
                "model": model,
                "session_id": thread_id,
                "uncached": max(0, (usage.get("inputTokens") or 0) - cached),
                "cache_read": cached,
                "cache_write": usage.get("cacheCreationTokens") or 0,
                "output": usage.get("outputTokens") or 0,
                "reasoning": usage.get("reasoningTokens") or 0,
            }
        )
    db.close()
    return rows


def request(url, key, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method="POST" if data else "GET")
    req.add_header("Authorization", f"Bearer {key}")
    if data:
        req.add_header("Content-Type", "application/json")
    with urllib.request.urlopen(req, timeout=120) as response:
        return json.load(response)


def summarize(rows):
    totals, sessions = defaultdict(Counter), defaultdict(set)
    for row in rows:
        key = (row["provider"], row["model"])
        totals[key]["rows"] += 1
        totals[key]["tokens"] += row["uncached"] + row["cache_read"] + row["cache_write"] + row["output"]
        sessions[row["provider"]].add(row["session_id"])
    for (provider, model), counts in sorted(totals.items(), key=lambda kv: -kv[1]["tokens"]):
        print(f"  {provider:12} {model:32} {counts['rows']:7} rows {counts['tokens'] / 1e6:10.2f}M tokens")
    for provider, ids in sorted(sessions.items()):
        print(f"  {provider:12} {len(ids - {''})} sessions")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--url", help="CLIProxyAPI base URL, e.g. https://cliproxy.example.com")
    parser.add_argument("--t3-dir", default=os.path.expanduser("~/.t3/userdata"))
    parser.add_argument(
        "--before",
        type=int,
        help="only rows before this Unix time in ms (default: first live record)",
    )
    parser.add_argument("--dry-run", action="store_true", help="print what would be sent and stop")
    args = parser.parse_args()
    if not args.url and not args.dry_run:
        parser.error("--url is required unless --dry-run is set")

    rows = scan_cache_rows(args.t3_dir) + antigravity_rows(args.t3_dir)
    base = args.url.rstrip("/") + "/usage-collector/v1" if args.url else None
    key = None
    if base and (not args.dry_run or args.before is None):
        key = os.environ.get("CLIPROXY_MANAGEMENT_KEY") or getpass.getpass("CLIProxyAPI management key: ")

    before = args.before
    if before is None and base:
        health = request(f"{base}/health", key)
        before = health.get("live_oldest")
    if before:
        print(f"Skipping rows at or after {datetime.fromtimestamp(before / 1000)} (the collector has those).")
        rows = [row for row in rows if row["ts"] < before]

    print(f"{len(rows)} rows from {args.t3_dir}:")
    summarize(rows)
    if args.dry_run:
        return

    received = stored = 0
    for start in range(0, len(rows), BATCH):
        result = request(f"{base}/import", key, {"source": "t3", "rows": rows[start:start + BATCH]})
        received += result.get("received", 0)
        stored += result.get("stored", 0)
    print(f"Sent {received} rows; the collector stored {stored} new ones.")


if __name__ == "__main__":
    try:
        main()
    except urllib.error.HTTPError as exc:
        sys.exit(f"collector answered {exc.code}: {exc.read().decode(errors='replace')}")
