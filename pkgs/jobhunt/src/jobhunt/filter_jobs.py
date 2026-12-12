"""Location, salary, and seniority filters applied after Hirebase returns jobs.

Hirebase's salary filter is a single currency, and a remote role paid in USD
would disappear if we asked for 20 LPA in INR on the API. Filtering here keeps
unknown salaries (most India postings omit pay) and drops a role only when its
listed pay is entirely under the floor.
"""

from __future__ import annotations

import hashlib
import re
from urllib.parse import urlparse

from jobhunt.config import Config
from jobhunt.models import Job

# Location strings only. City names that are also common words are left out.
_FOREIGN = (
    "united states",
    "united kingdom",
    "u.s.a",
    "u.s.",
    "usa",
    "canada",
    "germany",
    "france",
    "australia",
    "singapore",
    "netherlands",
    "ireland",
    "united arab emirates",
    "dubai",
    "sweden",
    "norway",
    "denmark",
    "finland",
    "switzerland",
    "spain",
    "italy",
    "portugal",
    "poland",
    "brazil",
    "mexico",
    "japan",
    "south korea",
    "china",
    "israel",
    "new zealand",
    "estonia",
    "lithuania",
    "romania",
    "czech",
    "austria",
    "belgium",
)
_UNRESTRICTED = ("worldwide", "anywhere", "global", "earth", "international")
_INR = {"INR", "RS", "₹", "RUPEES", "RUPEE"}
_USD = {"USD", "$", "US$"}
_EUR = {"EUR", "€"}
_GBP = {"GBP", "£"}


def normalize_job(raw: dict, config: Config) -> Job:
    title = str(raw.get("job_title") or raw.get("title") or "").strip()
    company = str(raw.get("company_name") or raw.get("company") or "").strip()
    url = _first_url(raw.get("application_link")) or _first_url(raw.get("company_link"))
    high, label = format_salary(raw, config)
    locations = location_text(raw)
    return Job(
        id=stable_id(raw),
        title=title,
        company=company,
        company_domain=domain_of(_first_url(raw.get("company_link"))),
        company_linkedin=company_linkedin(raw),
        url=url,
        description=str(raw.get("description") or "").strip(),
        location_type=str(raw.get("location_type") or "").strip(),
        location_text=locations,
        salary_high_lpa=high,
        salary_label=label,
        yoe_min=_yoe_min(raw),
        date_posted=_date_posted(raw.get("date_posted")),
        expired=bool(raw.get("expired")),
        raw=raw,
    )


def rejection_reason(job: Job, config: Config) -> str | None:
    if not job.title or not job.company:
        return "missing title or company"
    if job.expired:
        return "posting is expired"
    if not accepts_location(job):
        where = job.location_text or job.location_type or "unspecified location"
        return f"location is not India or remote-from-India ({where})"
    max_years = config.targets.max_years_asked
    if job.yoe_min is not None and max_years is not None and job.yoe_min > max_years:
        return f"asks for {job.yoe_min:g}+ years, above max_years_asked {max_years:g}"
    if job.salary_high_lpa is None and config.targets.require_known_salary:
        return "salary is not listed"
    if job.salary_high_lpa is not None and job.salary_high_lpa < config.targets.min_lpa:
        return (
            f"listed pay tops out around {job.salary_high_lpa:.0f} LPA, "
            f"under {config.targets.min_lpa:g} LPA"
        )
    return None


def accepts_location(job: Job) -> bool:
    blob = job.location_text.lower()
    if mentions_india(blob) or _structured_india(job.raw):
        return True
    if any(word in blob for word in _UNRESTRICTED):
        return True
    remote = "remote" in job.location_type.lower() or blob.strip() in {
        "remote",
        "remote solely",
        "remote ok",
    }
    foreign = mentions_foreign(blob)
    if remote and not foreign:
        return True
    return False


_INDIA_PLACES = (
    "bengaluru",
    "bangalore",
    "hyderabad",
    "mumbai",
    "pune",
    "chennai",
    "delhi",
    "new delhi",
    "noida",
    "gurgaon",
    "gurugram",
    "kolkata",
    "ahmedabad",
    "jaipur",
    "kochi",
    "karnataka",
    "telangana",
    "maharashtra",
    "tamil nadu",
    "kerala",
    "gujarat",
    "haryana",
)


def mentions_india(text: str) -> bool:
    if re.search(r"\b(india|bharat)\b", text, re.IGNORECASE):
        return True
    lowered = text.lower()
    return any(re.search(rf"\b{re.escape(place)}\b", lowered) for place in _INDIA_PLACES)


def mentions_foreign(text: str) -> bool:
    lowered = text.lower()
    if any(name in lowered for name in _FOREIGN):
        return True
    return re.search(r"\b(us|usa|u\.s\.a?\.?|uk)\b", lowered) is not None


def stable_id(raw: dict) -> str:
    source_id = raw.get("_id") or raw.get("id")
    if source_id:
        return str(source_id)
    basis = "|".join(
        [
            str(raw.get("company_name") or ""),
            str(raw.get("job_title") or ""),
            str(raw.get("application_link") or raw.get("company_link") or ""),
        ]
    ).lower()
    return hashlib.sha256(basis.encode()).hexdigest()[:16]


def domain_of(url: str | None) -> str | None:
    if not url:
        return None
    if "://" not in url:
        url = "https://" + url
    host = urlparse(url).hostname or ""
    if host.startswith("www."):
        host = host[4:]
    return host or None


def company_linkedin(raw: dict) -> str | None:
    data = raw.get("company_data")
    if isinstance(data, dict):
        for key in ("linkedin_link", "linkedin", "linkedin_url"):
            if data.get(key):
                return str(data[key])
    for key in ("company_data.linkedin_link", "linkedin_link"):
        if raw.get(key):
            return str(raw[key])
    return None


def location_text(raw: dict) -> str:
    locs = raw.get("locations") or []
    parts: list[str] = []
    if isinstance(locs, str):
        parts.append(locs)
    elif isinstance(locs, list):
        for loc in locs:
            if isinstance(loc, str):
                parts.append(loc)
            elif isinstance(loc, dict):
                bits = [
                    loc.get("city"),
                    loc.get("region") or loc.get("state"),
                    loc.get("country") or loc.get("name"),
                ]
                parts.append(", ".join(str(bit) for bit in bits if bit))
    extra = raw.get("location")
    if isinstance(extra, str) and extra not in parts:
        parts.append(extra)
    return "; ".join(part for part in parts if part)


def format_salary(raw: dict, config: Config) -> tuple[float | None, str]:
    for key in ("salary_annual", "salary_range"):
        block = raw.get(key)
        if not isinstance(block, dict):
            continue
        high = block.get("max")
        if high is None:
            high = block.get("min")
        if high is None:
            continue
        low = block.get("min")
        currency = str(
            block.get("currency") or block.get("currency_code") or raw.get("currency") or ""
        )
        period = str(block.get("period") or block.get("unit") or block.get("interval") or "year")
        amount = _to_annual(float(high), period)
        low_amount = _to_annual(float(low), period) if low is not None else None
        lpa = to_lpa(amount, currency, config)
        if lpa is None:
            continue
        label = _salary_label(low_amount, amount, currency, lpa)
        return lpa, label
    return None, "salary not listed"


def to_lpa(annual_amount: float, currency: str, config: Config) -> float | None:
    code = currency.upper().strip()
    if code in _INR:
        inr = annual_amount
    elif code in _USD:
        inr = annual_amount * config.fx.usd
    elif code in _EUR:
        inr = annual_amount * config.fx.eur
    elif code in _GBP:
        inr = annual_amount * config.fx.gbp
    else:
        return None
    return inr / 100_000


def _salary_label(
    low_annual: float | None,
    high_annual: float,
    currency: str,
    high_lpa: float,
) -> str:
    code = currency.upper().strip()
    if code in _INR:
        if low_annual is not None:
            return f"{low_annual / 100_000:.0f}–{high_annual / 100_000:.0f} LPA"
        return f"about {high_lpa:.0f} LPA"
    if low_annual is not None:
        return (
            f"{_money(low_annual)}–{_money(high_annual)} {code} "
            f"(about {high_lpa:.0f} LPA at the top of the range)"
        )
    return f"{_money(high_annual)} {code} (about {high_lpa:.0f} LPA)"


def _money(amount: float) -> str:
    if amount >= 1000:
        return f"{amount:,.0f}"
    return f"{amount:g}"


def _to_annual(amount: float, period: str) -> float:
    lowered = period.lower()
    if "month" in lowered:
        return amount * 12
    if "hour" in lowered:
        return amount * 2080
    if "week" in lowered:
        return amount * 52
    if "day" in lowered:
        return amount * 260
    return amount


def _yoe_min(raw: dict) -> float | None:
    yoe = raw.get("yoe_range")
    if isinstance(yoe, dict) and yoe.get("min") is not None:
        return float(yoe["min"])
    return None


def _date_posted(value: object) -> str | None:
    if value is None:
        return None
    return str(value)


def _first_url(value: object) -> str | None:
    if isinstance(value, str) and value.strip():
        return value.strip()
    if isinstance(value, list):
        for item in value:
            if isinstance(item, str) and item.strip():
                return item.strip()
    return None


def _structured_india(raw: dict) -> bool:
    locs = raw.get("locations") or []
    if not isinstance(locs, list):
        return False
    for loc in locs:
        if not isinstance(loc, dict):
            continue
        for key in ("country_code", "countryCode"):
            if str(loc.get(key) or "").upper() in {"IN", "IND"}:
                return True
    return False
