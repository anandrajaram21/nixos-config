from pathlib import Path

from jobhunt.config import load_config
from jobhunt.filter_jobs import normalize_job, rejection_reason

ROOT = Path(__file__).resolve().parents[1]
CONFIG = load_config(ROOT / "profile.toml")


def _job(**overrides):
    raw = {
        "_id": "x",
        "job_title": "Backend Engineer",
        "company_name": "Example",
        "company_link": "https://example.com",
        "location_type": "Remote",
        "locations": [{"country": "India"}],
        "salary_annual": {"min": 2_000_000, "max": 2_400_000, "currency": "INR"},
        "expired": False,
    }
    raw.update(overrides)
    return normalize_job(raw, CONFIG)


def test_india_role_is_kept():
    assert rejection_reason(_job(), CONFIG) is None


def test_hyderabad_without_country_is_kept():
    job = _job(locations=[{"city": "Hyderabad"}], location_type="Hybrid")
    assert rejection_reason(job, CONFIG) is None


def test_us_remote_is_dropped():
    job = _job(
        location_type="Remote",
        locations=[{"city": "Austin", "country": "United States"}],
        salary_annual={"min": 160000, "max": 180000, "currency": "USD"},
    )
    assert "location" in rejection_reason(job, CONFIG)


def test_unrestricted_remote_is_kept():
    job = _job(location_type="Remote", locations=["Worldwide"], salary_annual=None)
    assert rejection_reason(job, CONFIG) is None


def test_low_inr_salary_is_dropped():
    job = _job(salary_annual={"min": 800_000, "max": 900_000, "currency": "INR"})
    assert "LPA" in rejection_reason(job, CONFIG)


def test_unknown_salary_is_kept():
    job = _job(salary_annual=None, salary_range=None)
    assert rejection_reason(job, CONFIG) is None


def test_usd_above_floor_converts():
    job = _job(
        location_type="Remote",
        locations=[{"country": "India"}],
        salary_annual={"min": 80_000, "max": 100_000, "currency": "USD"},
    )
    assert job.salary_high_lpa is not None
    assert job.salary_high_lpa > 20
    assert rejection_reason(job, CONFIG) is None


def test_expired_is_dropped():
    assert "expired" in rejection_reason(_job(expired=True), CONFIG)


def test_high_years_is_dropped():
    job = _job(yoe_range={"min": 10, "max": 15})
    assert "years" in rejection_reason(job, CONFIG)
