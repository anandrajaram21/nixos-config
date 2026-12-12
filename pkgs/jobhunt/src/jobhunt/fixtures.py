"""Offline stand-ins for Firecrawl and the chat model.

Used by tests and by `jobhunt run --fixtures`. The jobs, people, and drafts are
synthetic. Nothing here talks to the network.
"""

from __future__ import annotations

import json
import re
from pathlib import Path

from jobhunt.tailor import OUTREACH_MARK, RESUME_MARK

_CONTACTS = {
    "northwind": ("Priya Shah", "Engineering Manager"),
    "southline": ("Arun Mehta", "Head of Engineering"),
    "harborops": ("Meera Iyer", "Technical Recruiter"),
    "brightmint": ("Kabir Das", "Engineering Manager"),
}


class FixtureAlexandria:
    def __init__(self) -> None:
        self.credits = 0.0
        self.calls: list[tuple[str, str, dict]] = []

    def call(self, provider: str, capability: str, options: dict) -> dict:
        self.calls.append((provider, capability, options))
        if provider == "hirebase" and capability == "resumes/embed":
            self.credits += 5
            return {"result": {"embedding": [0.1, 0.2, 0.3, 0.4]}}
        if provider == "hirebase" and capability == "jobs/neural-search":
            jobs = [_backend(), _devops(), _united_states(), _low_pay(), _ai(), _expired()]
            self.credits += 4 * len(jobs)
            return {"jobs": jobs}
        if provider == "hirebase" and capability == "jobs/search":
            jobs = [_backend(), _sre()]
            self.credits += 2 * len(jobs)
            return {"jobs": jobs, "note": None}
        if provider == "apollo" and capability == "people/search":
            domains = options.get("q_organization_domains_list") or [""]
            domain = str(domains[0])
            name, role = _contact_for(domain)
            first, _, last = name.partition(" ")
            return {
                "people": [
                    {
                        "id": f"apollo-{domain}",
                        "first_name": first,
                        "last_name": (last[:1] + ".") if last else "",
                        "title": role,
                        "organization": {"primary_domain": domain},
                        "has_email": True,
                    }
                ]
            }
        if provider == "harvestapi" and capability == "linkedin/search-profiles":
            company = str(options.get("currentCompany") or "")
            name, role = _contact_for(company)
            slug = _contact_key(company)
            self.credits += 2
            return {
                "elements": [
                    {
                        "id": f"h-{slug}",
                        "publicIdentifier": f"example-{slug}",
                        "name": name,
                        "position": role,
                        "linkedinUrl": f"https://www.linkedin.com/in/example-{slug}",
                        "hidden": False,
                    }
                ]
            }
        raise AssertionError(f"fixture has no response for {provider}/{capability}")


class FixtureLLM:
    def __init__(self, resume_tex: str) -> None:
        self.resume_tex = resume_tex

    def complete(self, *, system: str, user: str, json_mode: bool = False) -> str:
        if json_mode or system.startswith("You score"):
            return json.dumps({"scores": _scores(user)})
        title = _field(user, "Title") or "this role"
        company = _field(user, "Company") or "the company"
        outreach = (
            f"Hello,\n\n"
            f"The {title} role at {company} looks close to the work I have been doing. "
            f"At rtCamp I spent a little over two years on WordPress, PHP, and React, "
            f"and the piece I am most proud of is a site synchronization plugin. "
            f"A lot of that was APIs, business logic, authentication, and databases, "
            f"which is the part of this posting I would want to work on. "
            f"On my own time I have been building small agents and CLI tools, including wp-fast "
            f"and InputLock.\n\n"
            f"I am based in India and looking for backend, DevOps, systems, or AI-engineering work. "
            f"Happy to walk through the plugin or wp-fast if that is useful.\n\n"
            f"Anand"
        )
        return f"{OUTREACH_MARK}\n{outreach}\n\n{RESUME_MARK}\n{self.resume_tex}\n"


def _scores(user: str) -> list[dict]:
    scores = []
    parts = re.split(r"(?=^ID: J\d+)", user, flags=re.MULTILINE)
    for part in parts:
        match = re.match(r"ID: (J\d+)", part)
        if not match:
            continue
        company = _field(part, "Company") or ""
        if "Brightmint" in company:
            score, why = 42, "The posting is thin and does not connect to the backend work at rtCamp."
        elif "Northwind" in company:
            score, why = (
                92,
                "Backend APIs and authentication line up with your API, auth, and database work at rtCamp.",
            )
        elif "Southline" in company:
            score, why = (
                84,
                "DevOps and systems work fits the NixOS home server and the operational side of your projects.",
            )
        elif "Harbor" in company:
            score, why = (
                80,
                "Site reliability is a step from product backend work, but the systems projects are relevant.",
            )
        else:
            score, why = 70, "Partial overlap with his backend and systems work."
        scores.append({"id": match.group(1), "score": score, "reasoning": why})
    return scores


def _field(text: str, name: str) -> str | None:
    match = re.search(rf"^{re.escape(name)}: (.+)$", text, re.MULTILINE)
    if not match:
        return None
    return match.group(1).strip()


def _contact_key(hint: str) -> str:
    lowered = hint.lower()
    for key in _CONTACTS:
        if key in lowered:
            return key
    return "example"


def _contact_for(hint: str) -> tuple[str, str]:
    key = _contact_key(hint)
    return _CONTACTS.get(key, ("Priya Shah", "Engineering Manager"))


def _job(
    job_id: str,
    title: str,
    company: str,
    domain: str,
    *,
    location_type: str,
    locations: list,
    salary: dict | None,
    description: str,
    expired: bool = False,
) -> dict:
    return {
        "_id": job_id,
        "job_title": title,
        "company_name": company,
        "company_slug": domain.split(".")[0],
        "company_link": f"https://{domain}",
        "company_data": {"linkedin_link": f"https://www.linkedin.com/company/{domain.split('.')[0]}"},
        "application_link": f"https://{domain}/jobs/{job_id}",
        "description": description,
        "job_type": "Full Time",
        "location_type": location_type,
        "locations": locations,
        "salary_annual": salary,
        "salary_range": salary,
        "yoe_range": {"min": 2, "max": 5},
        "date_posted": "2026-12-01",
        "expired": expired,
    }


def _backend() -> dict:
    return _job(
        "hb-backend",
        "Backend Engineer",
        "Northwind Labs",
        "northwind.example",
        location_type="Remote",
        locations=[{"city": "Bengaluru", "region": "Karnataka", "country": "India"}],
        salary={"min": 2_800_000, "max": 3_200_000, "currency": "INR"},
        description=(
            "Build and own HTTP APIs, authentication, and the PostgreSQL schema "
            "for a multi-tenant product. PHP experience is welcome."
        ),
    )


def _devops() -> dict:
    return _job(
        "hb-devops",
        "DevOps Engineer",
        "Southline Systems",
        "southline.example",
        location_type="In-Person",
        locations=[{"city": "Bengaluru", "region": "Karnataka", "country": "India"}],
        salary={"min": 3_200_000, "max": 3_600_000, "currency": "INR"},
        description="Linux, CI, and the path from a git push to a running service. Some on-call.",
    )


def _united_states() -> dict:
    return _job(
        "hb-us",
        "Software Engineer",
        "Contoso US",
        "contoso.example",
        location_type="Remote",
        locations=[{"city": "Austin", "region": "Texas", "country": "United States"}],
        salary={"min": 160_000, "max": 180_000, "currency": "USD"},
        description="Remote within the United States only. Backend services in Go.",
    )


def _low_pay() -> dict:
    return _job(
        "hb-low",
        "Backend Engineer",
        "Smallshop",
        "smallshop.example",
        location_type="In-Person",
        locations=[{"city": "Pune", "country": "India"}],
        salary={"min": 800_000, "max": 900_000, "currency": "INR"},
        description="Maintain a PHP shop site. Pay is 8 to 9 LPA.",
    )


def _ai() -> dict:
    return _job(
        "hb-ai",
        "AI Engineer",
        "Brightmint",
        "brightmint.example",
        location_type="Remote",
        locations=[{"country": "India"}],
        salary=None,
        description="A short posting that says AI and little else.",
    )


def _sre() -> dict:
    return _job(
        "hb-sre",
        "Site Reliability Engineer",
        "Harbor Ops",
        "harborops.example",
        location_type="Hybrid",
        locations=[{"city": "Hyderabad", "country": "India"}],
        salary={"min": 4_000_000, "max": 4_500_000, "currency": "INR"},
        description="Keep a Linux fleet healthy. Incident response and small automation.",
    )


def _expired() -> dict:
    job = _job(
        "hb-old",
        "Systems Engineer",
        "Gone Co",
        "goneco.example",
        location_type="In-Person",
        locations=[{"city": "Mumbai", "country": "India"}],
        salary={"min": 3_000_000, "max": 3_400_000, "currency": "INR"},
        description="This posting has closed.",
        expired=True,
    )
    return job


def load_fixture_llm(resume_path: Path) -> FixtureLLM:
    return FixtureLLM(resume_path.read_text())
