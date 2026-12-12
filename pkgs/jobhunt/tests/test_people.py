from jobhunt.models import Contact
from jobhunt.people import choose_contact


def test_contact_has_no_email_field():
    assert "email" not in Contact.__dataclass_fields__


def test_profile_link_wins_over_masked_apollo_preview():
    contact = choose_contact(
        [
            {
                "first_name": "Priya",
                "last_name": "S.",
                "title": "Engineering Manager",
                "has_email": True,
            }
        ],
        [
            {
                "name": "Priya Shah",
                "position": "Engineering Manager",
                "linkedinUrl": "https://www.linkedin.com/in/example-priya",
                "hidden": False,
            }
        ],
    )
    assert contact is not None
    assert contact.name == "Priya Shah"
    assert contact.profile_url == "https://www.linkedin.com/in/example-priya"
    assert contact.source == "harvestapi/linkedin/search-profiles"


def test_hidden_linkedin_member_falls_back_to_apollo_without_a_link():
    contact = choose_contact(
        [{"first_name": "Arun", "last_name": "M.", "title": "Technical Recruiter"}],
        [{"name": "LinkedIn Member", "hidden": True, "linkedinUrl": ""}],
    )
    assert contact is not None
    assert contact.profile_url is None
    assert contact.name == "Arun M."
    assert "work email" in (contact.note or "")


def test_manager_is_preferred_over_recruiter():
    contact = choose_contact(
        [
            {"first_name": "Sam", "last_name": "R.", "title": "Technical Recruiter"},
            {"first_name": "Ada", "last_name": "L.", "title": "Head of Engineering"},
        ],
        [],
    )
    assert contact is not None
    assert contact.name.startswith("Ada")
