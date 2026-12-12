"""Firecrawl Alexandria job tools.

Every call is POST {base}/v2/scrape with an `alexandria` object. There is no
separate /jobs endpoint. Discovery of these contracts is free; execution spends
Firecrawl credits. See pkgs/jobhunt/README.md for the contracts this uses.
"""

from __future__ import annotations

import logging
from typing import Any

from jobhunt.http_client import HttpClient, HttpError

log = logging.getLogger("jobhunt.firecrawl")

SCRAPE_PATH = "/v2/scrape"


class FirecrawlError(HttpError):
    pass


class Alexandria:
    def __init__(
        self,
        api_key: str,
        *,
        base_url: str = "https://api.firecrawl.dev",
        http: HttpClient | None = None,
        timeout: int = 120,
    ) -> None:
        self.api_key = api_key
        self.base_url = base_url.rstrip("/")
        self.http = http or HttpClient()
        self.timeout = timeout
        self.credits = 0.0

    def call(self, provider: str, capability: str, options: dict[str, Any]) -> dict:
        what = f"firecrawl {provider}/{capability}"
        log.info("calling %s", what)
        try:
            body = self.http.post_json(
                self.base_url + SCRAPE_PATH,
                {"alexandria": {"provider": provider, "capability": capability, "options": options}},
                {"Authorization": f"Bearer {self.api_key}"},
                timeout=self.timeout,
                what=what,
            )
        except HttpError as exc:
            if exc.action_url:
                log.error(
                    "%s needs provider terms accepted before it can run: %s",
                    what,
                    exc.action_url,
                )
            raise FirecrawlError(
                str(exc),
                status=exc.status,
                code=exc.code,
                action_url=exc.action_url,
                retryable=exc.retryable,
                body=exc.body,
            ) from exc
        payload, credits = extract_payload(body, what)
        if credits:
            self.credits += credits
            log.info("%s reported %s credits (running total %s)", what, credits, self.credits)
        note = payload.get("note")
        fallback = payload.get("title_fallback")
        if note or fallback:
            log.warning("%s: %s title_fallback=%s", what, note or "", fallback)
        return payload


def extract_payload(body: dict, what: str) -> tuple[dict, float]:
    """Accept the raw HTTP envelope and the unwrapped SDK shape."""
    if body.get("success") is False:
        _raise_tool_error(body, what)
    data = body.get("data") if isinstance(body.get("data"), dict) else body
    alexandria = data.get("alexandria") if isinstance(data, dict) else None
    if isinstance(alexandria, list) and alexandria:
        item = alexandria[0]
        if not isinstance(item, dict):
            raise FirecrawlError(f"{what} returned an unexpected alexandria entry")
        if item.get("success") is False or _is_error_code(item.get("error")):
            _raise_tool_error(item, what)
        payload = item.get("data")
        credits = _credits(item.get("creditsCost"))
        if not isinstance(payload, dict):
            payload = {}
        return payload, credits
    if isinstance(data, dict):
        return data, _credits(body.get("creditsCost"))
    raise FirecrawlError(f"{what} returned no data")


def extract_jobs(payload: dict) -> list[dict]:
    jobs = payload.get("jobs")
    if not isinstance(jobs, list) and isinstance(payload.get("result"), dict):
        jobs = payload["result"].get("jobs")
    if not isinstance(jobs, list):
        return []
    return [job for job in jobs if isinstance(job, dict)]


def extract_embedding(payload: dict) -> list[float] | None:
    result = payload.get("result") if isinstance(payload.get("result"), dict) else payload
    embedding = result.get("embedding")
    if not isinstance(embedding, list) or not embedding:
        return None
    if not all(isinstance(item, (int, float)) for item in embedding):
        return None
    return [float(item) for item in embedding]


def _raise_tool_error(obj: dict, what: str) -> None:
    code = obj.get("code")
    error = obj.get("error")
    if code is None and isinstance(error, str):
        code = error if " " not in error else None
    message = obj.get("message") or error or "request failed"
    action = obj.get("requiresAction")
    action_url = action.get("url") if isinstance(action, dict) else None
    extra = f" Accept the provider terms at {action_url}." if action_url else ""
    raise FirecrawlError(
        f"{what} failed: {message}.{extra}".rstrip("."),
        code=str(code) if code else None,
        action_url=str(action_url) if action_url else None,
        retryable=False,
    )


def _is_error_code(value: object) -> bool:
    return isinstance(value, str) and value.isupper() and " " not in value


def _credits(value: object) -> float:
    if isinstance(value, (int, float)):
        return float(value)
    return 0.0
