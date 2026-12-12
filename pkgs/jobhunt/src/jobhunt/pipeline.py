"""One unattended run: search, filter, score, draft, and digest the owner.

This module never submits an application and never addresses a message to a
company or a hiring contact. The transport receives one recipient, taken from
the config.
"""

from __future__ import annotations

import hashlib
import logging
import shutil
import time
from datetime import datetime
from pathlib import Path

from jobhunt.brief import candidate_brief
from jobhunt.compile_tex import write_and_compile
from jobhunt.config import Config, Secrets
from jobhunt.digest import attachment_paths, render, subject
from jobhunt.errors import ConfigError
from jobhunt.filter_jobs import normalize_job, rejection_reason
from jobhunt.firecrawl import (
    Alexandria,
    FirecrawlError,
    extract_embedding,
    extract_jobs,
)
from jobhunt.github_projects import fetch_readmes
from jobhunt.llm import LLM, LLMError
from jobhunt.locking import RunLock
from jobhunt.models import Job, ScoredJob
from jobhunt.notify import DigestMessage
from jobhunt.people import lookup_contact
from jobhunt.rank import score_jobs
from jobhunt.resume_text import latex_to_text
from jobhunt.store import Store
from jobhunt.tailor import contact_text_for, tailor

log = logging.getLogger("jobhunt")


def run_pipeline(
    config: Config,
    secrets: Secrets,
    *,
    mode: str,
    dry_run: bool,
    fixtures: Path | None = None,
    client: Alexandria | None = None,
    llm: LLM | None = None,
    transport=None,
) -> str:
    if mode not in {"weekly", "exceptional"}:
        raise ConfigError(f"unknown mode {mode!r}")
    resume_path = Path(config.paths.resume)
    if not resume_path.is_file():
        raise ConfigError(
            f"resume not found: {resume_path}. Copy the LaTeX resume to that path."
        )
    state_path = Path(config.paths.state)
    output_root = Path(config.paths.output)
    lock_path = state_path.with_suffix(".lock")
    with RunLock(lock_path):
        store = Store(state_path, readonly=dry_run)
        try:
            return _run(
                config,
                secrets,
                mode=mode,
                dry_run=dry_run,
                fixtures=fixtures,
                client=client,
                llm=llm,
                transport=transport,
                store=store,
                resume_path=resume_path,
                output_root=output_root,
            )
        finally:
            store.close()


def _run(
    config: Config,
    secrets: Secrets,
    *,
    mode: str,
    dry_run: bool,
    fixtures: Path | None,
    client: Alexandria | None,
    llm: LLM | None,
    transport,
    store: Store,
    resume_path: Path,
    output_root: Path,
) -> str:
    resume_tex = resume_path.read_text()
    resume_text = latex_to_text(resume_tex)
    if not resume_text:
        raise ConfigError(f"resume at {resume_path} produced no text")
    projects = fetch_readmes(
        config.github.username,
        list(config.github.repos),
        store=store,
        fixtures=fixtures,
    )
    brief = candidate_brief(config, resume_text, projects)
    search = client or _real_client(secrets)
    kept, dropped = _discover(config, search, store, resume_text)
    log.info("kept %s roles after filters; dropped %s", len(kept), dropped)
    already = store.notified_ids()
    fresh = [job for job in kept if job.id not in already]
    log.info("%s roles already sent on an earlier run", len(kept) - len(fresh))
    model = llm or _real_llm(config, secrets)
    scored = _score(config, model, store, fresh, brief)
    threshold = config.alerts.exceptional_min if mode == "exceptional" else config.alerts.min_fit
    eligible = [item for item in scored if item.score >= threshold]
    eligible.sort(key=lambda item: (-item.score, -(item.job.salary_high_lpa or 0), item.job.id))
    chosen = eligible[: config.alerts.top_n]
    log.info(
        "%s roles scored, %s at or above %s, sending up to %s",
        len(scored),
        len(eligible),
        threshold,
        len(chosen),
    )
    run_dir = output_root / datetime.now().strftime("%Y%m%dT%H%M%S")
    if chosen and not dry_run:
        run_dir.mkdir(parents=True, exist_ok=True)
    elif chosen:
        run_dir.mkdir(parents=True, exist_ok=True)
    for item in chosen:
        _enrich(config, search, model, item, brief, resume_tex, run_dir)
    when = datetime.now().astimezone()
    body = render(config, chosen, mode=mode, dry_run=dry_run, when=when)
    if mode == "exceptional" and not chosen:
        log.info("no exceptional matches; not sending mail")
        print(body, end="" if body.endswith("\n") else "\n")
        return body
    if not chosen and not config.alerts.email_when_empty:
        log.info("no roles to send")
        print(body, end="" if body.endswith("\n") else "\n")
        return body
    message = DigestMessage(
        recipient=config.smtp.to_addr,
        sender_name=config.candidate.name,
        sender_address=config.smtp.from_addr or config.smtp.to_addr,
        subject=subject(mode, len(chosen), when),
        body=body,
        attachments=tuple(attachment_paths(chosen)),
    )
    if transport is None:
        from jobhunt.notify import build_transport

        transport = build_transport(
            config,
            secrets.smtp_password,
            dry_run=dry_run,
        )
    transport.deliver(message)
    if not dry_run and chosen:
        store.mark_notified([item.job.id for item in chosen])
        _prune(output_root)
    credits = getattr(search, "credits", None)
    if credits:
        log.info("Firecrawl credits reported this run: %s", credits)
    return body


def _discover(
    config: Config,
    client: Alexandria,
    store: Store,
    resume_text: str,
) -> tuple[list[Job], int]:
    embedding = _embedding(config, client, store, resume_text)
    query = _query(config)
    raw_jobs: list[dict] = []
    ok_calls = 0
    failed_calls = 0
    for search_pass in config.search.passes:
        lexical = _lexical(config, search_pass)
        for page in range(1, config.search.pages + 1):
            neural_options: dict = {
                "lexical": lexical,
                "limit": config.search.neural_limit,
                "page": page,
            }
            if embedding is not None:
                neural_options["embedding"] = embedding
            else:
                neural_options["query"] = query
            if config.search.score_threshold is not None:
                neural_options["score_threshold"] = config.search.score_threshold
            found, ok = _safe_jobs(
                client, "hirebase", "jobs/neural-search", neural_options, search_pass.name
            )
            raw_jobs.extend(found)
            ok_calls += int(ok)
            failed_calls += int(not ok)
            salary_options = {
                **lexical,
                "sort_by": "salary",
                "limit": config.search.salary_limit,
                "page": page,
            }
            found, ok = _safe_jobs(client, "hirebase", "jobs/search", salary_options, search_pass.name)
            raw_jobs.extend(found)
            ok_calls += int(ok)
            failed_calls += int(not ok)
    if failed_calls and ok_calls == 0:
        raise FirecrawlError("every Firecrawl job search failed; see the log for the provider errors")
    if not raw_jobs:
        log.warning("job search returned no postings")
    seen: dict[str, Job] = {}
    rejected: set[str] = set()
    dropped = 0
    for raw in raw_jobs:
        job = normalize_job(raw, config)
        if job.id in seen or job.id in rejected:
            continue
        reason = rejection_reason(job, config)
        if reason:
            rejected.add(job.id)
            dropped += 1
            log.info("drop %s at %s: %s", job.title, job.company, reason)
            continue
        seen[job.id] = job
    kept = sorted(seen.values(), key=lambda job: job.id)
    return kept, dropped


def _safe_jobs(
    client, provider: str, capability: str, options: dict, pass_name: str
) -> tuple[list[dict], bool]:
    try:
        payload = client.call(provider, capability, options)
    except FirecrawlError as exc:
        log.error("%s %s/%s failed: %s", pass_name, provider, capability, exc)
        return [], False
    jobs = extract_jobs(payload)
    log.info("%s %s/%s returned %s jobs", pass_name, provider, capability, len(jobs))
    return jobs, True


def _embedding(config: Config, client: Alexandria, store: Store, resume_text: str) -> list[float] | None:
    digest = hashlib.sha256(resume_text.encode()).hexdigest()
    cached = store.get_embedding(digest)
    if cached:
        log.info("using cached resume embedding")
        return cached
    text = resume_text[:200_000]
    try:
        payload = client.call("hirebase", "resumes/embed", {"resume_text": text})
    except FirecrawlError as exc:
        log.warning("resume embedding failed, falling back to a text query: %s", exc)
        return None
    embedding = extract_embedding(payload)
    if not embedding:
        log.warning("resume embedding response had no embedding; using a text query")
        return None
    store.save_embedding(digest, embedding)
    return embedding


def _query(config: Config) -> str:
    titles = ", ".join(config.targets.titles)
    return (
        f"{config.candidate.headline} Target roles: {titles}. "
        f"{config.candidate.summary}"
    )[:2000]


def _lexical(config: Config, search_pass) -> dict:
    lexical: dict = {}
    if config.targets.titles:
        lexical["job_titles"] = list(config.targets.titles)
    if config.targets.keywords:
        lexical["keywords"] = list(config.targets.keywords)
    if config.targets.job_types:
        lexical["job_types"] = list(config.targets.job_types)
    if search_pass.location_types:
        lexical["location_types"] = list(search_pass.location_types)
    if search_pass.geo_locations:
        lexical["geo_locations"] = [dict(item) for item in search_pass.geo_locations]
    if config.search.hide_recruiting_agencies:
        # The published contract types this field as a string.
        lexical["hide_recruiting_agencies"] = "true"
    return lexical


def _score(config: Config, llm: LLM, store: Store, jobs: list[Job], brief: str) -> list[ScoredJob]:
    need: list[Job] = []
    scored: list[ScoredJob] = []
    for job in jobs:
        saved = store.saved_score(job.id)
        if saved is not None:
            score, reasoning = saved
            scored.append(ScoredJob(job=job, score=score, reasoning=reasoning))
            continue
        need.append(job)
    if need:
        fresh = score_jobs(llm, need, brief)
        for job in need:
            score, reasoning = fresh.get(job.id, (0, "The model did not return a score."))
            store.save_score(job.id, job.title, job.company, job.url, score, reasoning)
            scored.append(ScoredJob(job=job, score=score, reasoning=reasoning))
    return scored


def _enrich(
    config: Config,
    client: Alexandria,
    llm: LLM,
    item: ScoredJob,
    brief: str,
    resume_tex: str,
    run_dir: Path,
) -> None:
    job = item.job
    if config.people.enabled:
        try:
            item.contact = lookup_contact(
                client,
                job,
                titles=list(config.people.titles),
                profile_links=config.people.profile_links,
            )
        except Exception:
            log.exception("hiring-contact lookup failed for %s", job.id)
    try:
        outreach, tex = tailor(
            llm,
            job=job,
            contact_text=contact_text_for(item.contact),
            brief=brief,
            resume_tex=resume_tex,
        )
        item.outreach = outreach
        item.resume_tex = tex
    except (LLMError, ValueError) as exc:
        log.error("could not draft %s at %s: %s", job.title, job.company, exc)
        item.outreach = ""
        item.compile_note = "The draft could not be written. The fit note above is all there is for this role."
        return
    slug = _slug(job.company, job.title)
    pdf_path = run_dir / f"{slug}.pdf"
    tex_path, compiled, note = write_and_compile(tex, pdf_path)
    item.tex_path = str(tex_path)
    item.compile_note = note
    if compiled:
        item.pdf_path = str(pdf_path)


def _slug(*parts: str) -> str:
    raw = "-".join(parts)
    cleaned = []
    for char in raw:
        if char.isascii() and char.isalnum():
            cleaned.append(char)
        else:
            cleaned.append("-")
    slug = "".join(cleaned).strip("-")
    while "--" in slug:
        slug = slug.replace("--", "-")
    return (slug or "resume")[:80]


def _prune(output_root: Path, *, days: int = 30) -> None:
    if not output_root.is_dir():
        return
    cutoff = time.time() - days * 86400
    for child in output_root.iterdir():
        try:
            if child.is_dir() and child.stat().st_mtime < cutoff:
                shutil.rmtree(child)
        except OSError as exc:
            log.warning("could not prune %s: %s", child, exc)


def _real_client(secrets: Secrets) -> Alexandria:
    if not secrets.firecrawl_key:
        raise ConfigError("Firecrawl API key is missing")
    return Alexandria(secrets.firecrawl_key)


def _real_llm(config: Config, secrets: Secrets) -> LLM:
    if not secrets.deepseek_key:
        raise ConfigError("DeepSeek API key is missing")
    return LLM(
        base_url=config.llm.base_url,
        api_key=secrets.deepseek_key,
        model=config.llm.model,
        thinking=config.llm.thinking,
        timeout=config.llm.timeout_seconds,
    )
