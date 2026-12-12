from __future__ import annotations

from dataclasses import dataclass, field


@dataclass(frozen=True)
class Contact:
    """A person Firecrawl returned. Email addresses are never stored."""

    name: str
    role: str
    profile_url: str | None
    source: str
    note: str | None = None


@dataclass
class Job:
    id: str
    title: str
    company: str
    company_domain: str | None
    company_linkedin: str | None
    url: str | None
    description: str
    location_type: str
    location_text: str
    salary_high_lpa: float | None
    salary_label: str
    yoe_min: float | None
    date_posted: str | None
    expired: bool
    raw: dict = field(repr=False)


@dataclass
class ScoredJob:
    job: Job
    score: int
    reasoning: str
    contact: Contact | None = None
    outreach: str = ""
    resume_tex: str = ""
    pdf_path: str | None = None
    tex_path: str | None = None
    compile_note: str = ""
