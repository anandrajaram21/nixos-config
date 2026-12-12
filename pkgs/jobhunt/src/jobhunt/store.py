"""SQLite memory of jobs already sent, plus cached resume embeddings."""

from __future__ import annotations

import json
import sqlite3
from pathlib import Path


class Store:
    def __init__(self, path: Path, *, readonly: bool = False) -> None:
        self.path = path
        self.readonly = readonly
        if readonly and path.is_file():
            self.conn = sqlite3.connect(f"file:{path}?mode=ro", uri=True)
            migrate = False
        elif readonly:
            self.conn = sqlite3.connect(":memory:")
            migrate = True
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            self.conn = sqlite3.connect(path)
            migrate = True
        self.conn.row_factory = sqlite3.Row
        self.conn.execute("PRAGMA busy_timeout = 5000")
        if migrate:
            self._migrate()

    def _migrate(self) -> None:
        self.conn.executescript(
            """
            CREATE TABLE IF NOT EXISTS jobs (
              id TEXT PRIMARY KEY,
              title TEXT,
              company TEXT,
              url TEXT,
              fit_score INTEGER,
              fit_reasoning TEXT,
              status TEXT NOT NULL,
              first_seen TEXT NOT NULL DEFAULT (datetime('now')),
              notified_at TEXT
            );
            CREATE TABLE IF NOT EXISTS embeddings (
              resume_sha256 TEXT PRIMARY KEY,
              embedding TEXT NOT NULL,
              created_at TEXT NOT NULL DEFAULT (datetime('now'))
            );
            CREATE TABLE IF NOT EXISTS github_cache (
              repo TEXT PRIMARY KEY,
              body TEXT,
              missing INTEGER NOT NULL DEFAULT 0,
              fetched_at TEXT NOT NULL DEFAULT (datetime('now'))
            );
            """
        )
        self.conn.commit()

    def notified_ids(self) -> set[str]:
        if self.readonly and self.path != Path(":memory:") and not self.path.exists():
            return set()
        rows = self.conn.execute("SELECT id FROM jobs WHERE status = 'notified'").fetchall()
        return {row["id"] for row in rows}

    def saved_score(self, job_id: str) -> tuple[int, str] | None:
        row = self.conn.execute(
            "SELECT fit_score, fit_reasoning FROM jobs WHERE id = ? AND fit_score IS NOT NULL",
            (job_id,),
        ).fetchone()
        if row is None:
            return None
        return int(row["fit_score"]), str(row["fit_reasoning"] or "")

    def save_score(self, job_id: str, title: str, company: str, url: str | None, score: int, reasoning: str) -> None:
        if self.readonly:
            return
        self.conn.execute(
            """
            INSERT INTO jobs (id, title, company, url, fit_score, fit_reasoning, status)
            VALUES (?, ?, ?, ?, ?, ?, 'scored')
            ON CONFLICT(id) DO UPDATE SET
              title = excluded.title,
              company = excluded.company,
              url = excluded.url,
              fit_score = excluded.fit_score,
              fit_reasoning = excluded.fit_reasoning,
              status = CASE WHEN jobs.status = 'notified' THEN jobs.status ELSE 'scored' END
            """,
            (job_id, title, company, url, score, reasoning),
        )
        self.conn.commit()

    def mark_notified(self, job_ids: list[str]) -> None:
        if self.readonly or not job_ids:
            return
        self.conn.executemany(
            """
            UPDATE jobs
            SET status = 'notified', notified_at = datetime('now')
            WHERE id = ?
            """,
            [(job_id,) for job_id in job_ids],
        )
        self.conn.commit()

    def get_embedding(self, digest: str) -> list[float] | None:
        row = self.conn.execute(
            "SELECT embedding FROM embeddings WHERE resume_sha256 = ?",
            (digest,),
        ).fetchone()
        if row is None:
            return None
        data = json.loads(row["embedding"])
        if isinstance(data, list):
            return [float(item) for item in data]
        return None

    def save_embedding(self, digest: str, embedding: list[float]) -> None:
        if self.readonly:
            return
        self.conn.execute(
            """
            INSERT INTO embeddings (resume_sha256, embedding)
            VALUES (?, ?)
            ON CONFLICT(resume_sha256) DO UPDATE SET embedding = excluded.embedding
            """,
            (digest, json.dumps(embedding)),
        )
        self.conn.commit()

    def cached_readme(self, repo: str, *, max_age_hours: int = 24) -> str | None:
        row = self.conn.execute(
            """
            SELECT body, missing FROM github_cache
            WHERE repo = ?
              AND fetched_at >= datetime('now', ?)
            """,
            (repo, f"-{max_age_hours} hours"),
        ).fetchone()
        if row is None:
            return None
        if row["missing"]:
            return ""
        return str(row["body"] or "")

    def save_readme(self, repo: str, body: str | None) -> None:
        if self.readonly:
            return
        self.conn.execute(
            """
            INSERT INTO github_cache (repo, body, missing)
            VALUES (?, ?, ?)
            ON CONFLICT(repo) DO UPDATE SET
              body = excluded.body,
              missing = excluded.missing,
              fetched_at = datetime('now')
            """,
            (repo, body, 1 if body is None else 0),
        )
        self.conn.commit()

    def close(self) -> None:
        self.conn.close()
