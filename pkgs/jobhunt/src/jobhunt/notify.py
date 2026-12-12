"""Digest delivery. The only implemented transport emails the configured recipient.

A Telegram transport can be added later by implementing deliver() and teaching
build_transport about it. Nothing in this module knows about hiring managers.
"""

from __future__ import annotations

import logging
import smtplib
import time
from dataclasses import dataclass
from email.message import EmailMessage
from email.utils import formataddr
from pathlib import Path

from jobhunt.config import Config

log = logging.getLogger("jobhunt.notify")


class RefusingToSend(Exception):
    """The digest was addressed to someone other than the configured recipient."""


@dataclass(frozen=True)
class DigestMessage:
    recipient: str
    sender_name: str
    sender_address: str
    subject: str
    body: str
    attachments: tuple[Path, ...]


class StdoutTransport:
    name = "stdout"

    def deliver(self, message: DigestMessage) -> None:
        print(message.body, end="" if message.body.endswith("\n") else "\n")
        if message.attachments:
            print("Attachments:")
            for path in message.attachments:
                print(f"- {path}")


class EmailTransport:
    name = "email"

    def __init__(self, config: Config, password: str, *, attempts: int = 3) -> None:
        self.config = config
        self.password = password
        self.attempts = attempts
        if not config.smtp.to_addr:
            raise RefusingToSend("smtp.to is empty, so there is nobody to send the digest to")

    def deliver(self, message: DigestMessage) -> None:
        expected = self.config.smtp.to_addr
        if message.recipient.lower() != expected.lower():
            raise RefusingToSend(
                f"refusing to email {message.recipient}; the only allowed recipient is {expected}"
            )
        email = _build_email(message)
        # Belt: the header we are about to send must be the one address.
        if email["To"].lower() != expected.lower():
            raise RefusingToSend(f"refusing to email {email['To']}")
        delay = 2.0
        last: Exception | None = None
        for attempt in range(1, self.attempts + 1):
            try:
                self._send(email)
                log.info("emailed digest to %s", expected)
                return
            except (TimeoutError, OSError, smtplib.SMTPException) as exc:
                last = exc
                log.warning("smtp attempt %s/%s failed: %s", attempt, self.attempts, exc)
                if attempt == self.attempts:
                    break
                time.sleep(delay)
                delay *= 2
        raise RuntimeError(f"could not email the digest to {expected}: {last}")

    def _send(self, email: EmailMessage) -> None:
        smtp_cfg = self.config.smtp
        with smtplib.SMTP(smtp_cfg.host, smtp_cfg.port, timeout=60) as smtp:
            smtp.ehlo()
            if smtp_cfg.starttls:
                smtp.starttls()
                smtp.ehlo()
            if smtp_cfg.username:
                smtp.login(smtp_cfg.username, self.password)
            smtp.send_message(email)


def build_transport(config: Config, password: str | None, *, dry_run: bool):
    if dry_run:
        return StdoutTransport()
    if not password:
        raise RefusingToSend("SMTP password is missing")
    return EmailTransport(config, password)


def _build_email(message: DigestMessage) -> EmailMessage:
    email = EmailMessage()
    email["From"] = formataddr((message.sender_name, message.sender_address))
    email["To"] = message.recipient
    email["Subject"] = message.subject
    email.set_content(message.body)
    for path in message.attachments:
        data = path.read_bytes()
        if path.suffix.lower() == ".pdf":
            email.add_attachment(data, maintype="application", subtype="pdf", filename=path.name)
        else:
            email.add_attachment(
                data,
                maintype="text",
                subtype="x-tex",
                filename=path.name,
            )
    return email
