"""Public READMEs for the repos listed in the profile."""

from __future__ import annotations

import logging
import urllib.error
from pathlib import Path

from jobhunt.http_client import HttpClient, HttpError
from jobhunt.store import Store

log = logging.getLogger("jobhunt.github")


def fetch_readmes(
    username: str,
    repos: list[str],
    *,
    store: Store,
    http: HttpClient | None = None,
    fixtures: Path | None = None,
) -> list[tuple[str, str]]:
    client = http or HttpClient()
    found: list[tuple[str, str]] = []
    for repo in repos:
        if fixtures is not None:
            path = fixtures / "github" / f"{repo}.md"
            if path.is_file():
                found.append((repo, path.read_text().strip()))
            else:
                log.info("fixture README missing for %s", repo)
                found.append((repo, "(no README in the fixture set)"))
            continue
        cached = store.cached_readme(repo)
        if cached is not None:
            if cached:
                found.append((repo, cached))
            else:
                log.info("%s has no README (cached)", repo)
            continue
        body = _fetch_one(client, username, repo)
        store.save_readme(repo, body)
        if body:
            found.append((repo, body))
    return found


def _fetch_one(http: HttpClient, username: str, repo: str) -> str | None:
    url = f"https://api.github.com/repos/{username}/{repo}/readme"
    try:
        text = http.get_text(
            url,
            {
                "Accept": "application/vnd.github.raw",
                "User-Agent": "jobhunt/0.1",
            },
            timeout=30,
            what=f"github readme {username}/{repo}",
        )
    except urllib.error.HTTPError as exc:
        if exc.code == 404:
            log.info("no README for %s/%s", username, repo)
            return None
        log.warning("could not fetch README for %s/%s: HTTP %s", username, repo, exc.code)
        return None
    except HttpError as exc:
        log.warning("could not fetch README for %s/%s: %s", username, repo, exc)
        return None
    text = text.strip()
    if len(text) > 20_000:
        text = text[:20_000]
    return text or None
