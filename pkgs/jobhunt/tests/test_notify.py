from pathlib import Path

import pytest

from jobhunt.config import load_config
from jobhunt.notify import DigestMessage, EmailTransport, RefusingToSend

ROOT = Path(__file__).resolve().parents[1]


def test_email_refuses_anyone_but_the_configured_recipient():
    config = load_config(ROOT / "profile.toml")
    transport = EmailTransport(config, "not-a-real-password")
    message = DigestMessage(
        recipient="hiring.manager@contoso.example",
        sender_name=config.candidate.name,
        sender_address=config.smtp.from_addr,
        subject="Job hunt",
        body="Nobody was contacted.\n",
        attachments=(),
    )
    with pytest.raises(RefusingToSend):
        transport.deliver(message)
