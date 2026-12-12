"""Hiring contacts from Firecrawl's people tools.

Apollo people/search is the free preview of the large people dataset: first
name, often a masked surname, title, and no profile URL. HarvestAPI's LinkedIn
profile search is what actually returns a profile link, and only when the job
includes a company LinkedIn URL. Apollo people/match is intentionally not
called: it returns a work email, and this program must not collect an address
it could send to.
"""

from __future__ import annotations

import logging
from typing import Any

from jobhunt.firecrawl import Alexandria, FirecrawlError
from jobhunt.models import Contact, Job

log = logging.getLogger("jobhunt.people")

_TITLE_RANK = (
    "engineering manager",
    "head of engineering",
    "director of engineering",
    "vp of engineering",
    "cto",
    "head of talent",
    "technical recruiter",
    "recruiter",
    "talent",
)


def lookup_contact(client: Alexandria, job: Job, *, titles: list[str], profile_links: bool) -> Contact | None:
    if not job.company_domain:
        log.info("no company domain for %s; skipping hiring-contact lookup", job.company)
        return None
    apollo_people: list[dict] = []
    try:
        payload = client.call(
            "apollo",
            "people/search",
            {
                "person_titles": titles,
                "q_organization_domains_list": [job.company_domain],
                "page": 1,
                "per_page": 5,
            },
        )
        apollo_people = _people(payload)
    except FirecrawlError as exc:
        log.warning("apollo people/search failed for %s: %s", job.company, exc)

    harvest_elements: list[dict] = []
    if profile_links and job.company_linkedin:
        title = _best_title(apollo_people) or (titles[0] if titles else "Engineering Manager")
        try:
            payload = client.call(
                "harvestapi",
                "linkedin/search-profiles",
                {"currentCompany": job.company_linkedin, "title": title},
            )
            harvest_elements = _elements(payload)
        except FirecrawlError as exc:
            log.warning("harvestapi linkedin search failed for %s: %s", job.company, exc)
    elif profile_links:
        log.info(
            "no company LinkedIn URL for %s; Apollo's preview has no profile link",
            job.company,
        )
    return choose_contact(apollo_people, harvest_elements)


def choose_contact(apollo_people: list[dict], harvest_elements: list[dict]) -> Contact | None:
    harvest = _best_harvest(harvest_elements)
    if harvest is not None:
        return harvest
    apollo = _best_apollo(apollo_people)
    if apollo is None:
        return None
    return Contact(
        name=apollo["name"],
        role=apollo["role"],
        profile_url=None,
        source="apollo/people/search",
        note=(
            "Apollo's free person search returns a first name, a masked surname, "
            "and a title. It does not include a profile link. "
            "people/match is not called, because that call returns a work email."
        ),
    )


def _best_harvest(elements: list[dict]) -> Contact | None:
    usable: list[tuple[int, Contact]] = []
    for element in elements:
        if element.get("hidden") is True:
            continue
        name = str(element.get("name") or "").strip()
        if not name or name.lower() == "linkedin member":
            continue
        url = str(element.get("linkedinUrl") or "").strip() or None
        if not url:
            continue
        role = str(element.get("position") or element.get("title") or "").strip()
        usable.append(
            (
                _rank(role),
                Contact(
                    name=name,
                    role=role,
                    profile_url=url,
                    source="harvestapi/linkedin/search-profiles",
                    note=None,
                ),
            )
        )
    if not usable:
        return None
    usable.sort(key=lambda item: item[0])
    return usable[0][1]


def _best_apollo(people: list[dict]) -> dict[str, str] | None:
    parsed: list[tuple[int, dict[str, str]]] = []
    for person in people:
        first = str(person.get("first_name") or "").strip()
        last = str(person.get("last_name") or "").strip()
        name = " ".join(part for part in (first, last) if part)
        role = str(person.get("title") or "").strip()
        if not name and not role:
            continue
        parsed.append((_rank(role), {"name": name or "Unknown", "role": role}))
    if not parsed:
        return None
    parsed.sort(key=lambda item: item[0])
    return parsed[0][1]


def _best_title(people: list[dict]) -> str | None:
    chosen = _best_apollo(people)
    if chosen and chosen["role"]:
        return chosen["role"]
    return None


def _rank(title: str) -> int:
    lowered = title.lower()
    for index, hint in enumerate(_TITLE_RANK):
        if hint in lowered:
            return index
    return len(_TITLE_RANK)


def _people(payload: dict) -> list[dict]:
    people = payload.get("people")
    if not isinstance(people, list) and isinstance(payload.get("result"), dict):
        people = payload["result"].get("people")
    if not isinstance(people, list):
        return []
    return [person for person in people if isinstance(person, dict)]


def _elements(payload: dict) -> list[dict]:
    elements = payload.get("elements")
    if not isinstance(elements, list) and isinstance(payload.get("result"), dict):
        elements = payload["result"].get("elements")
    if not isinstance(elements, list):
        return []
    return [element for element in elements if isinstance(element, dict)]


def contact_line(contact: Contact | None) -> str:
    if contact is None:
        return "none found"
    role = f", {contact.role}" if contact.role else ""
    url = f" {contact.profile_url}" if contact.profile_url else ""
    return f"{contact.name}{role}{url}".strip()


def as_prompt(contact: Contact | None) -> str:
    if contact is None:
        return "No hiring contact was found. Do not invent a name."
    lines = [f"{contact.name}, {contact.role}".strip(", ")]
    if contact.profile_url:
        lines.append(contact.profile_url)
    else:
        lines.append("No profile link.")
    return "\n".join(lines)


# Re-exported type alias used by tests that build raw provider dicts.
RawPerson = dict[str, Any]
