"""Small JSON HTTP client with retries for the unattended timer."""

from __future__ import annotations

import json
import logging
import socket
import time
import urllib.error
import urllib.request
from typing import Callable

log = logging.getLogger("jobhunt.http")

Sleep = Callable[[float], None]


class HttpError(Exception):
    def __init__(
        self,
        message: str,
        *,
        status: int | None = None,
        code: str | None = None,
        action_url: str | None = None,
        retryable: bool = False,
        body: str = "",
    ) -> None:
        super().__init__(message)
        self.status = status
        self.code = code
        self.action_url = action_url
        self.retryable = retryable
        self.body = body


def _snippet(raw: bytes) -> str:
    text = raw.decode("utf-8", errors="replace").strip()
    return text[:800]


class HttpClient:
    def __init__(self, *, sleep: Sleep = time.sleep, attempts: int = 4) -> None:
        self.sleep = sleep
        self.attempts = attempts

    def post_json(
        self,
        url: str,
        payload: dict,
        headers: dict[str, str],
        *,
        timeout: int,
        what: str,
    ) -> dict:
        data = json.dumps(payload).encode("utf-8")
        request_headers = {
            "Content-Type": "application/json",
            "Accept": "application/json",
            "User-Agent": "jobhunt/0.1",
            **headers,
        }
        delay = 2.0
        last: Exception | None = None
        for attempt in range(1, self.attempts + 1):
            try:
                return self._once(url, data, request_headers, timeout, what)
            except HttpError as exc:
                last = exc
                if not exc.retryable or attempt == self.attempts:
                    raise
                log.warning(
                    "%s failed (attempt %s/%s, HTTP %s): %s",
                    what,
                    attempt,
                    self.attempts,
                    exc.status,
                    exc,
                )
            except (TimeoutError, ConnectionError, socket.timeout, urllib.error.URLError) as exc:
                last = exc
                if attempt == self.attempts:
                    raise HttpError(f"{what} failed: {exc}", retryable=True) from exc
                log.warning(
                    "%s failed (attempt %s/%s): %s",
                    what,
                    attempt,
                    self.attempts,
                    exc,
                )
            self.sleep(delay)
            delay *= 2
        raise HttpError(f"{what} failed: {last}")

    def _once(
        self,
        url: str,
        data: bytes,
        headers: dict[str, str],
        timeout: int,
        what: str,
    ) -> dict:
        request = urllib.request.Request(url, data=data, headers=headers, method="POST")
        try:
            with urllib.request.urlopen(request, timeout=timeout) as response:
                raw = response.read()
                status = response.status
        except urllib.error.HTTPError as exc:
            raw = exc.read()
            self._raise_for_status(what, exc.code, raw)
            raise
        if status >= 400:
            self._raise_for_status(what, status, raw)
        return self._decode(what, raw)

    def get_text(self, url: str, headers: dict[str, str], *, timeout: int, what: str) -> str:
        request = urllib.request.Request(url, headers=headers, method="GET")
        delay = 2.0
        for attempt in range(1, self.attempts + 1):
            try:
                with urllib.request.urlopen(request, timeout=timeout) as response:
                    return response.read().decode("utf-8", errors="replace")
            except urllib.error.HTTPError as exc:
                if exc.code == 404:
                    raise
                if exc.code not in {408, 429, 500, 502, 503, 504} or attempt == self.attempts:
                    detail = _snippet(exc.read())
                    raise HttpError(
                        f"{what} failed: HTTP {exc.code} {detail}",
                        status=exc.code,
                        retryable=exc.code in {408, 429, 500, 502, 503, 504},
                    ) from exc
                log.warning("%s failed (attempt %s/%s): HTTP %s", what, attempt, self.attempts, exc.code)
            except (TimeoutError, ConnectionError, socket.timeout, urllib.error.URLError) as exc:
                if attempt == self.attempts:
                    raise HttpError(f"{what} failed: {exc}", retryable=True) from exc
                log.warning("%s failed (attempt %s/%s): %s", what, attempt, self.attempts, exc)
            self.sleep(delay)
            delay *= 2
        raise HttpError(f"{what} failed")

    @staticmethod
    def _decode(what: str, raw: bytes) -> dict:
        try:
            parsed = json.loads(raw.decode("utf-8"))
        except json.JSONDecodeError as exc:
            raise HttpError(
                f"{what} returned invalid JSON",
                retryable=True,
                body=_snippet(raw),
            ) from exc
        if not isinstance(parsed, dict):
            raise HttpError(f"{what} returned a {type(parsed).__name__}, expected an object")
        return parsed

    @staticmethod
    def _raise_for_status(what: str, status: int, raw: bytes) -> None:
        body = _snippet(raw)
        code = None
        action_url = None
        message = body or f"HTTP {status}"
        try:
            parsed = json.loads(raw.decode("utf-8"))
        except json.JSONDecodeError:
            parsed = None
        if isinstance(parsed, dict):
            code = parsed.get("code")
            error = parsed.get("error")
            if code is None and isinstance(error, str):
                code = error if " " not in error else None
            detail = parsed.get("message") or error or body
            if isinstance(detail, (dict, list)):
                detail = json.dumps(detail)
            message = str(detail)
            action = parsed.get("requiresAction")
            if isinstance(action, dict) and action.get("url"):
                action_url = str(action["url"])
        retryable = status in {408, 429, 500, 502, 503, 504}
        extra = f" Accept the provider terms at {action_url}." if action_url else ""
        raise HttpError(
            f"{what} failed: HTTP {status} {message}.{extra}".rstrip("."),
            status=status,
            code=str(code) if code else None,
            action_url=action_url,
            retryable=retryable,
            body=body,
        )
