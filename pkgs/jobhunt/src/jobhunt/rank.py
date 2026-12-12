"""Fit scores from the configured chat model. Hirebase neural search has no per-job score."""

from __future__ import annotations

import json
import logging
import re

from jobhunt.llm import LLM, LLMError
from jobhunt.models import Job

log = logging.getLogger("jobhunt.rank")

SCORE_SYSTEM = """You score how well one person's background fits open jobs.
Return JSON only, with this shape: {"scores":[{"id":"J1","score":0,"reasoning":"..."}]}
score is an integer from 0 to 100.
reasoning is one or two sentences a person would actually say, naming a specific overlap or a specific gap.
Use only the candidate facts in the prompt. Do not invent employers, projects, or numbers.
100 means he could do the job from what the facts already show. Below 50 is a poor match.
Do not suggest applying, emailing, or contacting the company."""


def score_jobs(llm: LLM, jobs: list[Job], brief: str) -> dict[str, tuple[int, str]]:
    if not jobs:
        return {}
    scored: dict[str, tuple[int, str]] = {}
    batch_size = 6
    for start in range(0, len(jobs), batch_size):
        batch = jobs[start : start + batch_size]
        ids = {f"J{index}": job for index, job in enumerate(batch, start=1)}
        user = _prompt(ids, brief)
        parsed = _complete(llm, user)
        for short_id, job in ids.items():
            if short_id not in parsed:
                log.warning("model returned no score for %s (%s)", job.id, job.title)
                scored[job.id] = (0, "The model did not return a score for this role.")
                continue
            score, reasoning = parsed[short_id]
            scored[job.id] = (score, reasoning)
    return scored


def _complete(llm: LLM, user: str) -> dict[str, tuple[int, str]]:
    last: Exception | None = None
    for attempt in (1, 2):
        try:
            raw = llm.complete(system=SCORE_SYSTEM, user=user, json_mode=True)
            return _parse_scores(raw)
        except (LLMError, json.JSONDecodeError, ValueError) as exc:
            last = exc
            log.warning("score request failed (attempt %s): %s", attempt, exc)
    raise LLMError(f"could not score jobs: {last}")


def _prompt(ids: dict[str, Job], brief: str) -> str:
    blocks = [brief, "", "Score every job below. Use the ID values exactly."]
    for short_id, job in ids.items():
        description = job.description[:2500]
        blocks.append(
            "\n".join(
                [
                    f"ID: {short_id}",
                    f"Title: {job.title}",
                    f"Company: {job.company}",
                    f"Location: {job.location_text or 'not listed'}",
                    f"Location type: {job.location_type or 'not listed'}",
                    f"Salary: {job.salary_label}",
                    f"URL: {job.url or 'not listed'}",
                    "Description:",
                    description or "(no description)",
                ]
            )
        )
    return "\n\n".join(blocks)


def _parse_scores(raw: str) -> dict[str, tuple[int, str]]:
    payload = _load_json(raw)
    rows = payload.get("scores") if isinstance(payload, dict) else None
    if not isinstance(rows, list):
        raise LLMError("score response had no scores array")
    found: dict[str, tuple[int, str]] = {}
    for row in rows:
        if not isinstance(row, dict) or "id" not in row:
            continue
        try:
            score = int(row.get("score", 0))
        except (TypeError, ValueError):
            score = 0
        score = max(0, min(100, score))
        reasoning = str(row.get("reasoning") or "").strip()
        found[str(row["id"])] = (score, reasoning)
    return found


def _load_json(raw: str) -> dict:
    text = raw.strip()
    text = re.sub(r"^```(?:json)?\s*", "", text)
    text = re.sub(r"\s*```$", "", text)
    try:
        payload = json.loads(text)
    except json.JSONDecodeError:
        start = text.find("{")
        end = text.rfind("}")
        if start < 0 or end <= start:
            raise
        payload = json.loads(text[start : end + 1])
    if not isinstance(payload, dict):
        raise LLMError("score response was not a JSON object")
    return payload
