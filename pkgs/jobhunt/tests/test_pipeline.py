import os
from dataclasses import replace
from pathlib import Path

from jobhunt.config import Secrets, load_config, with_paths
from jobhunt.fixtures import FixtureAlexandria, load_fixture_llm
from jobhunt.notify import DigestMessage
from jobhunt.pipeline import run_pipeline

ROOT = Path(__file__).resolve().parents[1]
FIXTURES = ROOT / "tests" / "fixtures"
TECTONIC = ROOT / "tests" / "fake-tectonic"


class Capture:
    def __init__(self) -> None:
        self.messages: list[DigestMessage] = []

    def deliver(self, message: DigestMessage) -> None:
        self.messages.append(message)


def _config(tmp_path: Path):
    config = load_config(ROOT / "profile.toml")
    return with_paths(
        config,
        resume=str(FIXTURES / "resume.tex"),
        state=str(tmp_path / "jobhunt.sqlite"),
        output=str(tmp_path / "out"),
    )


def _run(tmp_path: Path, *, mode="weekly", dry_run=False, transport=None, config=None):
    os.chmod(TECTONIC, 0o755)
    os.environ["JOBHUNT_TECTONIC"] = str(TECTONIC)
    config = config or _config(tmp_path)
    client = FixtureAlexandria()
    llm = load_fixture_llm(Path(config.paths.resume))
    body = run_pipeline(
        config,
        Secrets(None, None, None),
        mode=mode,
        dry_run=dry_run,
        fixtures=FIXTURES,
        client=client,
        llm=llm,
        transport=transport,
    )
    return body, client


def test_dry_run_prints_three_roles_and_does_not_record_them(tmp_path, capsys):
    body, client = _run(tmp_path, dry_run=True)
    printed = capsys.readouterr().out
    assert "Dry run" in printed
    assert "Nobody was contacted" in printed
    assert "Backend Engineer at Northwind Labs" in body
    assert "DevOps Engineer at Southline Systems" in body
    assert "Site Reliability Engineer at Harbor Ops" in body
    assert "Brightmint" not in body
    assert "Contoso" not in body
    assert "Smallshop" not in body
    assert "Gone Co" not in body
    assert "Priya Shah" in body
    assert "https://www.linkedin.com/in/example-" in body
    assert "has_email" not in body
    capabilities = [call[1] for call in client.calls]
    assert "resumes/embed" in capabilities
    assert "jobs/neural-search" in capabilities
    assert "jobs/search" in capabilities
    assert "people/search" in capabilities
    assert "linkedin/search-profiles" in capabilities
    assert "people/match" not in capabilities
    assert not (tmp_path / "jobhunt.sqlite").exists()
    pdfs = list((tmp_path / "out").rglob("*.pdf"))
    assert pdfs


def test_second_run_does_not_send_the_same_roles(tmp_path):
    config = _config(tmp_path)
    config = replace(
        config,
        alerts=replace(config.alerts, email_when_empty=False),
    )
    capture = Capture()
    _run(tmp_path, transport=capture, config=config)
    assert len(capture.messages) == 1
    assert capture.messages[0].recipient == "anandrajaram21@gmail.com"
    assert any(path.suffix == ".pdf" for path in capture.messages[0].attachments)
    capture_again = Capture()
    body, _ = _run(tmp_path, transport=capture_again, config=config)
    assert capture_again.messages == []
    assert "No new roles" in body


def test_exceptional_mode_keeps_only_the_high_score(tmp_path):
    capture = Capture()
    body, _ = _run(tmp_path, mode="exceptional", transport=capture)
    assert "Northwind Labs" in body
    assert "Southline" not in body
    assert "Harbor" not in body
    assert len(capture.messages) == 1
