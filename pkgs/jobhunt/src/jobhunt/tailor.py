"""Private outreach draft and a tailored copy of the base LaTeX resume."""

from __future__ import annotations

import logging
import re

from jobhunt.llm import LLM, LLMError
from jobhunt.models import Job
from jobhunt.people import as_prompt

log = logging.getLogger("jobhunt.tailor")

OUTREACH_MARK = "<<<OUTREACH>>>"
RESUME_MARK = "<<<RESUME>>>"

TAILOR_SYSTEM = f"""You prepare a private draft for the candidate himself.
He will read it and decide whether to send anything. You are not sending it, and nobody else will see it unless he sends it.

Output exactly two sections, in this order. Put these markers on their own lines and nowhere else:

{OUTREACH_MARK}
A note he could paste into an application form or an email he sends himself.
First person, as him. 90 to 160 words. Sound like a person writing to another person.
Do not open with "I hope this email finds you well" or a stack of buzzwords.
Mention one or two concrete things from his background that match this role.
If a hiring contact is named below, he may address them. Do not invent a name, a greeting, or a relationship.
Do not say that an application was submitted or that a message was sent.

{RESUME_MARK}
A complete LaTeX document.
Keep the same document class, packages, and section structure as the base resume.
Change emphasis, order, and the short summary so the true experience matches the role.
Do not add employers, projects, skills, dates, or numbers that are not in the base resume or the project notes.
The document must compile on its own.
Do not wrap it in markdown fences.
Do not repeat the markers inside the LaTeX.
"""


def tailor(llm: LLM, *, job: Job, contact_text: str, brief: str, resume_tex: str) -> tuple[str, str]:
    user = _user(job, contact_text, brief, resume_tex)
    last_error: Exception | None = None
    for attempt in (1, 2):
        try:
            raw = llm.complete(system=TAILOR_SYSTEM, user=user, json_mode=False)
            return parse_tailor(raw)
        except (LLMError, ValueError) as exc:
            last_error = exc
            log.warning("tailor attempt %s failed for %s: %s", attempt, job.id, exc)
            user = user + "\n\nYour previous reply could not be parsed. Reply again with the two markers only."
    raise LLMError(f"could not tailor {job.title} at {job.company}: {last_error}")


def parse_tailor(raw: str) -> tuple[str, str]:
    if OUTREACH_MARK not in raw or RESUME_MARK not in raw:
        raise ValueError("tailor reply is missing the outreach or resume marker")
    _, rest = raw.split(OUTREACH_MARK, 1)
    outreach, tex = rest.split(RESUME_MARK, 1)
    outreach = outreach.strip()
    tex = _strip_fence(tex.strip())
    if not outreach or not tex:
        raise ValueError("tailor reply had an empty section")
    if "\\documentclass" not in tex:
        raise ValueError("tailored resume has no documentclass")
    return outreach, tex


def _strip_fence(text: str) -> str:
    match = re.match(r"^```(?:latex|tex)?\s*(.*?)\s*```$", text, re.DOTALL)
    if match:
        return match.group(1).strip()
    return text


def _user(job: Job, contact_text: str, brief: str, resume_tex: str) -> str:
    tex = resume_tex if len(resume_tex) <= 60_000 else resume_tex[:60_000] + "\n% clipped\n"
    description = job.description[:4000]
    return "\n".join(
        [
            f"Title: {job.title}",
            f"Company: {job.company}",
            f"Location: {job.location_text or 'not listed'}",
            f"Location type: {job.location_type or 'not listed'}",
            f"Salary: {job.salary_label}",
            f"URL: {job.url or 'not listed'}",
            "Hiring contact:",
            contact_text,
            "",
            "Job description:",
            description or "(no description)",
            "",
            "Candidate:",
            brief,
            "",
            "Base resume (LaTeX):",
            tex,
        ]
    )


def contact_text_for(job_contact) -> str:
    return as_prompt(job_contact)
