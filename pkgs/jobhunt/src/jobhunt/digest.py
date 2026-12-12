from __future__ import annotations

from datetime import datetime
from pathlib import Path

from jobhunt.config import Config
from jobhunt.models import ScoredJob


def subject(mode: str, count: int, when: datetime) -> str:
    stamp = when.strftime("%d %b %Y")
    if count == 0:
        return f"Job hunt: no new roles ({stamp})"
    noun = "match" if count == 1 else "matches"
    if mode == "exceptional":
        return f"Job hunt: {count} exceptional {noun} ({stamp})"
    role = "role" if count == 1 else "roles"
    return f"Job hunt: {count} {role} ({stamp})"


def render(
    config: Config,
    jobs: list[ScoredJob],
    *,
    mode: str,
    dry_run: bool,
    when: datetime,
) -> str:
    name = config.candidate.name
    lines = []
    if dry_run:
        lines.append("Dry run. This digest was not emailed.")
    kind = "Exceptional-match scan" if mode == "exceptional" else "Weekly job hunt"
    lines.append(f"{kind} for {name}.")
    lines.append(
        "Nobody was contacted and no application was sent. "
        "These drafts are for you to send yourself, if you want to."
    )
    lines.append("")
    if not jobs:
        lines.append("No new roles cleared the filters and the fit score on this run.")
        return "\n".join(lines).rstrip() + "\n"
    lines.append(f"{len(jobs)} {'role' if len(jobs) == 1 else 'roles'}.")
    lines.append("")
    for index, scored in enumerate(jobs, start=1):
        job = scored.job
        lines.append(f"{index}. {job.title} at {job.company} — fit {scored.score}")
        where = " · ".join(
            part
            for part in (job.location_text, job.location_type, job.salary_label)
            if part
        )
        if where:
            lines.append(f"   {where}")
        if job.url:
            lines.append(f"   {job.url}")
        if job.date_posted:
            lines.append(f"   Posted: {job.date_posted}")
        if scored.reasoning:
            lines.append(f"   Why: {scored.reasoning}")
        if scored.contact is None:
            lines.append("   Hiring contact: none found")
        else:
            contact = scored.contact
            role = f", {contact.role}" if contact.role else ""
            lines.append(f"   Hiring contact: {contact.name}{role}")
            lines.append(f"   Source: {contact.source}")
            if contact.profile_url:
                lines.append(f"   Profile: {contact.profile_url}")
            elif contact.note:
                lines.append(f"   {contact.note}")
        if scored.compile_note:
            lines.append(f"   Resume: {scored.compile_note}")
        elif scored.pdf_path:
            lines.append(f"   Resume PDF: {Path(scored.pdf_path).name}")
        lines.append("   Draft:")
        draft = scored.outreach.strip() or "(no draft could be written for this role)"
        for line in draft.splitlines():
            lines.append(f"   {line}" if line else "")
        lines.append("")
    lines.append(f"Run finished {when.strftime('%Y-%m-%d %H:%M %Z').strip()}.")
    return "\n".join(lines).rstrip() + "\n"


def attachment_paths(jobs: list[ScoredJob]) -> list[Path]:
    paths: list[Path] = []
    for scored in jobs:
        if scored.pdf_path and Path(scored.pdf_path).is_file():
            paths.append(Path(scored.pdf_path))
        elif scored.tex_path and Path(scored.tex_path).is_file():
            paths.append(Path(scored.tex_path))
    return paths
