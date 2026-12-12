"""OpenAI-compatible chat client. The default model is DeepSeek V4.1 Flash.

DeepSeek's docs (checked December 2026) say `deepseek-flash` is served by
DeepSeek-V4.1-Flash, at https://api.deepseek.com/chat/completions. Thinking is
disabled for these calls so the reply is the JSON or the resume, not a
reasoning trace. The base URL is configurable for any compatible endpoint.
"""

from __future__ import annotations

import logging

from jobhunt.http_client import HttpClient, HttpError

log = logging.getLogger("jobhunt.llm")


class LLMError(HttpError):
    pass


class LLM:
    def __init__(
        self,
        *,
        base_url: str,
        api_key: str,
        model: str,
        thinking: str = "disabled",
        timeout: int = 180,
        http: HttpClient | None = None,
    ) -> None:
        self.base_url = base_url.rstrip("/")
        self.api_key = api_key
        self.model = model
        self.thinking = thinking
        self.timeout = timeout
        self.http = http or HttpClient()

    def complete(self, *, system: str, user: str, json_mode: bool = False) -> str:
        body: dict = {
            "model": self.model,
            "messages": [
                {"role": "system", "content": system},
                {"role": "user", "content": user},
            ],
            "stream": False,
        }
        if self.thinking == "disabled":
            body["thinking"] = {"type": "disabled"}
        if json_mode:
            body["response_format"] = {"type": "json_object"}
        try:
            return self._once(body)
        except LLMError as exc:
            if "thinking" in body and exc.status == 400 and "thinking" in str(exc).lower():
                log.warning("endpoint rejected the thinking field; retrying without it")
                body.pop("thinking", None)
                return self._once(body)
            raise

    def _once(self, body: dict) -> str:
        url = _chat_url(self.base_url)
        try:
            payload = self.http.post_json(
                url,
                body,
                {"Authorization": f"Bearer {self.api_key}"},
                timeout=self.timeout,
                what=f"llm {self.model}",
            )
        except HttpError as exc:
            raise LLMError(
                str(exc),
                status=exc.status,
                code=exc.code,
                retryable=exc.retryable,
                body=exc.body,
            ) from exc
        choices = payload.get("choices")
        if not isinstance(choices, list) or not choices:
            raise LLMError("llm response had no choices")
        message = choices[0].get("message") if isinstance(choices[0], dict) else None
        if not isinstance(message, dict):
            raise LLMError("llm response had no message")
        content = message.get("content") or ""
        if not str(content).strip():
            raise LLMError("llm response was empty")
        return str(content)


def _chat_url(base_url: str) -> str:
    if base_url.endswith("/chat/completions"):
        return base_url
    return base_url + "/chat/completions"
