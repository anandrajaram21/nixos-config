import pytest

from jobhunt.firecrawl import FirecrawlError, extract_embedding, extract_jobs, extract_payload


def test_http_envelope():
    body = {
        "success": True,
        "data": {
            "alexandria": [
                {
                    "success": True,
                    "provider": "hirebase",
                    "capability": "jobs/search",
                    "creditsCost": 4,
                    "data": {"jobs": [{"_id": "a", "job_title": "Backend Engineer"}]},
                }
            ]
        },
    }
    payload, credits = extract_payload(body, "firecrawl hirebase/jobs/search")
    assert credits == 4
    assert extract_jobs(payload)[0]["_id"] == "a"


def test_embedding_shape():
    payload, _ = extract_payload(
        {"result": {"embedding": [0.1, 0.2]}},
        "embed",
    )
    assert extract_embedding(payload) == [0.1, 0.2]


def test_terms_error_includes_url():
    body = {
        "success": False,
        "code": "THIRD_PARTY_DATA_TERMS_REQUIRED",
        "error": "terms required",
        "requiresAction": {"url": "https://www.firecrawl.dev/app/terms"},
    }
    with pytest.raises(FirecrawlError) as caught:
        extract_payload(body, "firecrawl hirebase/jobs/search")
    assert caught.value.action_url == "https://www.firecrawl.dev/app/terms"
    assert "THIRD_PARTY_DATA_TERMS_REQUIRED" in (caught.value.code or "")
