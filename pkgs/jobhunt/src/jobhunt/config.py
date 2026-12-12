"""Profile, service overlay, and secret files.

The profile is the file he edits (career, filters, thresholds). On saturn the
Nix module writes an overlay that replaces paths and forces the digest
recipient to the owner email. Secrets are never read from either file.
"""

from __future__ import annotations

import json
import os
import tomllib
from dataclasses import dataclass, replace
from pathlib import Path

from jobhunt.errors import ConfigError


@dataclass(frozen=True)
class Candidate:
    name: str
    email: str
    github: str
    location: str
    years_experience: int
    headline: str
    summary: str
    extra_notes: str


@dataclass(frozen=True)
class Experience:
    employer: str
    duration: str
    focus: tuple[str, ...]
    highlight: str
    also: tuple[str, ...]


@dataclass(frozen=True)
class Targets:
    roles: tuple[str, ...]
    titles: tuple[str, ...]
    keywords: tuple[str, ...]
    min_lpa: float
    require_known_salary: bool
    max_years_asked: float | None
    job_types: tuple[str, ...]


@dataclass(frozen=True)
class Fx:
    usd: float
    eur: float
    gbp: float


@dataclass(frozen=True)
class Github:
    username: str
    repos: tuple[str, ...]


@dataclass(frozen=True)
class SearchPass:
    name: str
    location_types: tuple[str, ...]
    geo_locations: tuple[dict, ...]


@dataclass(frozen=True)
class Search:
    neural_limit: int
    salary_limit: int
    pages: int
    score_threshold: float | None
    hide_recruiting_agencies: bool
    passes: tuple[SearchPass, ...]


@dataclass(frozen=True)
class People:
    enabled: bool
    titles: tuple[str, ...]
    profile_links: bool


@dataclass(frozen=True)
class Llm:
    base_url: str
    model: str
    thinking: str
    timeout_seconds: int


@dataclass(frozen=True)
class Smtp:
    host: str
    port: int
    username: str
    from_addr: str
    to_addr: str
    starttls: bool


@dataclass(frozen=True)
class Alerts:
    top_n: int
    min_fit: int
    exceptional_min: int
    email_when_empty: bool
    transport: str


@dataclass(frozen=True)
class Paths:
    resume: str
    state: str
    output: str


@dataclass(frozen=True)
class Secrets:
    firecrawl_key: str | None
    deepseek_key: str | None
    smtp_password: str | None


@dataclass(frozen=True)
class Config:
    candidate: Candidate
    experiences: tuple[Experience, ...]
    targets: Targets
    fx: Fx
    github: Github
    search: Search
    people: People
    llm: Llm
    smtp: Smtp
    alerts: Alerts
    paths: Paths


def load_config(path: Path, overlay_path: Path | None = None) -> Config:
    if not path.is_file():
        raise ConfigError(f"config not found: {path}")
    with path.open("rb") as handle:
        raw = tomllib.load(handle)
    if overlay_path is not None:
        if not overlay_path.is_file():
            raise ConfigError(f"overlay not found: {overlay_path}")
        overlay = json.loads(overlay_path.read_text())
        if not isinstance(overlay, dict):
            raise ConfigError("overlay must be a JSON object")
        raw = deep_merge(raw, overlay)
    return parse_config(raw)


def parse_config(raw: dict) -> Config:
    candidate_raw = _table(raw, "candidate")
    targets_raw = _table(raw, "targets")
    titles = _strings(targets_raw, "titles")
    bad_titles = [title for title in titles if not _title_ok(title)]
    if bad_titles:
        raise ConfigError(
            "each job title must be 1 to 3 words (Hirebase matches every word). "
            f"Fix targets.titles: {', '.join(bad_titles)}"
        )
    experiences = tuple(_experience(item) for item in raw.get("experience", []))
    passes_raw = raw.get("search", {}).get("passes") if isinstance(raw.get("search"), dict) else None
    if not passes_raw:
        raise ConfigError("search.passes is empty; add at least one location pass")
    search_raw = _table(raw, "search")
    passes = tuple(_pass(item) for item in passes_raw)
    threshold = search_raw.get("score_threshold")
    if threshold is not None and not isinstance(threshold, (int, float)):
        raise ConfigError("search.score_threshold must be a number from 0 to 1, or omitted")
    alerts_raw = _table(raw, "alerts")
    transport = str(alerts_raw.get("transport", "email"))
    if transport != "email":
        raise ConfigError(
            f"alerts.transport is {transport!r}. Only email is implemented. "
            "See jobhunt.notify for the transport interface."
        )
    smtp_raw = _table(raw, "smtp")
    paths_raw = raw.get("paths") if isinstance(raw.get("paths"), dict) else {}
    people_raw = raw.get("people") if isinstance(raw.get("people"), dict) else {}
    fx_raw = raw.get("fx") if isinstance(raw.get("fx"), dict) else {}
    github_raw = _table(raw, "github")
    llm_raw = _table(raw, "llm")
    thinking = str(llm_raw.get("thinking", "disabled"))
    if thinking not in {"disabled", "enabled"}:
        raise ConfigError("llm.thinking must be disabled or enabled")
    min_lpa = float(targets_raw.get("min_lpa", 20))
    if min_lpa <= 0:
        raise ConfigError("targets.min_lpa must be greater than 0")
    return Config(
        candidate=Candidate(
            name=_need(candidate_raw, "name"),
            email=_need(candidate_raw, "email"),
            github=_need(candidate_raw, "github"),
            location=str(candidate_raw.get("location", "")),
            years_experience=int(candidate_raw.get("years_experience", 0)),
            headline=str(candidate_raw.get("headline", "")),
            summary=str(candidate_raw.get("summary", "")).strip(),
            extra_notes=str(candidate_raw.get("extra_notes", "")).strip(),
        ),
        experiences=experiences,
        targets=Targets(
            roles=_strings(targets_raw, "roles"),
            titles=tuple(titles),
            keywords=_strings(targets_raw, "keywords"),
            min_lpa=min_lpa,
            require_known_salary=bool(targets_raw.get("require_known_salary", False)),
            max_years_asked=_optional_float(targets_raw.get("max_years_asked")),
            job_types=tuple(_strings(targets_raw, "job_types") or ("Full Time",)),
        ),
        fx=Fx(
            usd=float(fx_raw.get("usd", 85)),
            eur=float(fx_raw.get("eur", 99)),
            gbp=float(fx_raw.get("gbp", 113)),
        ),
        github=Github(
            username=_need(github_raw, "username"),
            repos=tuple(_strings(github_raw, "repos")),
        ),
        search=Search(
            neural_limit=int(search_raw.get("neural_limit", 8)),
            salary_limit=int(search_raw.get("salary_limit", 8)),
            pages=int(search_raw.get("pages", 1)),
            score_threshold=float(threshold) if threshold is not None else None,
            hide_recruiting_agencies=bool(search_raw.get("hide_recruiting_agencies", True)),
            passes=passes,
        ),
        people=People(
            enabled=bool(people_raw.get("enabled", True)),
            titles=tuple(
                _strings(people_raw, "titles")
                or (
                    "Engineering Manager",
                    "Head of Engineering",
                    "Director of Engineering",
                    "Technical Recruiter",
                )
            ),
            profile_links=bool(people_raw.get("profile_links", True)),
        ),
        llm=Llm(
            base_url=str(llm_raw.get("base_url", "https://api.deepseek.com")).rstrip("/"),
            model=str(llm_raw.get("model", "deepseek-flash")),
            thinking=thinking,
            timeout_seconds=int(llm_raw.get("timeout_seconds", 180)),
        ),
        smtp=Smtp(
            host=str(smtp_raw.get("host", "")),
            port=int(smtp_raw.get("port", 587)),
            username=str(smtp_raw.get("username", "")),
            from_addr=str(smtp_raw.get("from", "")),
            to_addr=str(smtp_raw.get("to", "")),
            starttls=bool(smtp_raw.get("starttls", True)),
        ),
        alerts=Alerts(
            top_n=int(alerts_raw.get("top_n", 5)),
            min_fit=int(alerts_raw.get("min_fit", 60)),
            exceptional_min=int(alerts_raw.get("exceptional_min", 88)),
            email_when_empty=bool(alerts_raw.get("email_when_empty", True)),
            transport=transport,
        ),
        paths=Paths(
            resume=str(paths_raw.get("resume", "")),
            state=str(paths_raw.get("state", "")),
            output=str(paths_raw.get("output", "")),
        ),
    )


def with_paths(
    config: Config,
    *,
    resume: str | None = None,
    state: str | None = None,
    output: str | None = None,
) -> Config:
    paths = config.paths
    return replace(
        config,
        paths=replace(
            paths,
            resume=resume or paths.resume,
            state=state or paths.state,
            output=output or paths.output,
        ),
    )


def load_secrets() -> Secrets:
    return Secrets(
        firecrawl_key=_secret("JOBHUNT_FIRECRAWL_KEY", "JOBHUNT_FIRECRAWL_KEY_FILE"),
        deepseek_key=_secret("JOBHUNT_DEEPSEEK_KEY", "JOBHUNT_DEEPSEEK_KEY_FILE"),
        smtp_password=_secret("JOBHUNT_SMTP_PASSWORD", "JOBHUNT_SMTP_PASSWORD_FILE"),
    )


def require_secrets(secrets: Secrets, *, dry_run: bool, fixtures: bool) -> None:
    if not fixtures:
        if not secrets.firecrawl_key:
            raise ConfigError(
                "Firecrawl API key is missing. Set JOBHUNT_FIRECRAWL_KEY_FILE "
                "or JOBHUNT_FIRECRAWL_KEY."
            )
        if not secrets.deepseek_key:
            raise ConfigError(
                "DeepSeek API key is missing. Set JOBHUNT_DEEPSEEK_KEY_FILE "
                "or JOBHUNT_DEEPSEEK_KEY."
            )
    if not dry_run and not secrets.smtp_password:
        raise ConfigError(
            "SMTP password is missing. Set JOBHUNT_SMTP_PASSWORD_FILE "
            "or JOBHUNT_SMTP_PASSWORD. A dry run does not need it."
        )


def deep_merge(base: dict, overlay: dict) -> dict:
    merged = dict(base)
    for key, value in overlay.items():
        current = merged.get(key)
        if isinstance(current, dict) and isinstance(value, dict):
            merged[key] = deep_merge(current, value)
        else:
            merged[key] = value
    return merged


def _secret(value_env: str, file_env: str) -> str | None:
    path = os.environ.get(file_env)
    if path:
        file_path = Path(path)
        if not file_path.is_file():
            raise ConfigError(f"{file_env} does not exist: {path}")
        text = file_path.read_text().strip()
        if not text:
            raise ConfigError(f"{file_env} is empty: {path}")
        return text
    value = os.environ.get(value_env)
    if value is None:
        return None
    value = value.strip()
    return value or None


def _table(raw: dict, key: str) -> dict:
    value = raw.get(key)
    if not isinstance(value, dict):
        raise ConfigError(f"[{key}] is missing from the config")
    return value


def _need(table: dict, key: str) -> str:
    value = table.get(key)
    if not isinstance(value, str) or not value.strip():
        raise ConfigError(f"config field {key} is empty")
    return value.strip()


def _strings(table: dict, key: str) -> list[str]:
    value = table.get(key, [])
    if value is None:
        return []
    if not isinstance(value, list) or not all(isinstance(item, str) for item in value):
        raise ConfigError(f"{key} must be a list of strings")
    return [item.strip() for item in value if item.strip()]


def _experience(item: object) -> Experience:
    if not isinstance(item, dict):
        raise ConfigError("each [[experience]] entry must be a table")
    return Experience(
        employer=_need(item, "employer"),
        duration=str(item.get("duration", "")),
        focus=tuple(_strings(item, "focus")),
        highlight=str(item.get("highlight", "")).strip(),
        also=tuple(_strings(item, "also")),
    )


def _pass(item: object) -> SearchPass:
    if not isinstance(item, dict):
        raise ConfigError("each [[search.passes]] entry must be a table")
    geos = item.get("geo_locations", [])
    if not isinstance(geos, list):
        raise ConfigError("search.passes.geo_locations must be a list of tables")
    clean_geos = []
    for geo in geos:
        if not isinstance(geo, dict):
            raise ConfigError("each geo_locations entry must be a table with country, region, or city")
        clean_geos.append({key: value for key, value in geo.items() if value})
    return SearchPass(
        name=_need(item, "name"),
        location_types=tuple(_strings(item, "location_types")),
        geo_locations=tuple(clean_geos),
    )


def _optional_float(value: object) -> float | None:
    if value is None or value == "":
        return None
    return float(value)


def _title_ok(title: str) -> bool:
    words = title.split()
    return 1 <= len(words) <= 3
