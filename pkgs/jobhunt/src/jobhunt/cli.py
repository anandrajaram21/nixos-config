"""Command line. `jobhunt run --dry-run` prints the digest and sends nothing."""

from __future__ import annotations

import argparse
import logging
import os
import sys
from pathlib import Path

from jobhunt import __version__
from jobhunt.config import load_config, load_secrets, require_secrets, with_paths
from jobhunt.errors import AlreadyRunning, ConfigError
from jobhunt.fixtures import FixtureAlexandria, load_fixture_llm
from jobhunt.log import setup_logging
from jobhunt.pipeline import run_pipeline

log = logging.getLogger("jobhunt")


def main(argv: list[str] | None = None) -> int:
    setup_logging()
    parser = argparse.ArgumentParser(
        prog="jobhunt",
        description=(
            "Search for roles and email a digest to the configured recipient. "
            "It never applies and never contacts a company."
        ),
    )
    parser.add_argument("--version", action="version", version=f"jobhunt {__version__}")
    sub = parser.add_subparsers(dest="command", required=True)
    run = sub.add_parser("run", help="search, score, and deliver a digest")
    run.add_argument("--dry-run", action="store_true", help="print the digest instead of emailing it")
    run.add_argument("--mode", choices=("weekly", "exceptional"), default="weekly")
    run.add_argument("--config", type=Path, help="profile TOML (default: /etc/jobhunt/profile.toml)")
    run.add_argument("--overlay", type=Path, help="JSON overlay from the Nix module")
    run.add_argument("--fixtures", type=Path, help="use built-in fake Firecrawl and model responses")
    run.add_argument("--resume", type=Path, help="LaTeX resume, overriding paths.resume")
    run.add_argument("--state", type=Path, help="SQLite path, overriding paths.state")
    run.add_argument("--output", type=Path, help="directory for generated resumes")
    args = parser.parse_args(argv)
    if args.command == "run":
        return _run(args)
    parser.error(f"unknown command {args.command}")
    return 2


def _run(args: argparse.Namespace) -> int:
    try:
        config_path = _resolve(args.config, "JOBHUNT_CONFIG", Path("/etc/jobhunt/profile.toml"))
        overlay = _resolve_optional(args.overlay, "JOBHUNT_OVERLAY", Path("/etc/jobhunt/overlay.json"))
        config = load_config(config_path, overlay)
        config = with_paths(
            config,
            resume=str(args.resume) if args.resume else None,
            state=str(args.state) if args.state else None,
            output=str(args.output) if args.output else None,
        )
        if not config.paths.resume or not config.paths.state or not config.paths.output:
            raise ConfigError("paths.resume, paths.state, and paths.output must be set")
        secrets = load_secrets()
        fixtures = args.fixtures
        require_secrets(secrets, dry_run=args.dry_run, fixtures=fixtures is not None)
        client = None
        llm = None
        if fixtures is not None:
            if not fixtures.is_dir():
                raise ConfigError(f"fixtures directory not found: {fixtures}")
            client = FixtureAlexandria()
            llm = load_fixture_llm(Path(config.paths.resume))
        run_pipeline(
            config,
            secrets,
            mode=args.mode,
            dry_run=args.dry_run,
            fixtures=fixtures,
            client=client,
            llm=llm,
        )
    except AlreadyRunning:
        log.info("another jobhunt run is in progress; leaving it to finish")
        return 0
    except ConfigError as exc:
        log.error("%s", exc)
        return 2
    except Exception:
        log.exception("job hunt failed")
        return 1
    return 0


def _resolve(explicit: Path | None, env: str, default: Path) -> Path:
    if explicit is not None:
        return explicit
    if os.environ.get(env):
        return Path(os.environ[env])
    if default.is_file():
        return default
    raise ConfigError(f"pass --config, or set {env}")


def _resolve_optional(explicit: Path | None, env: str, default: Path) -> Path | None:
    if explicit is not None:
        return explicit
    if os.environ.get(env):
        return Path(os.environ[env])
    if default.is_file():
        return default
    return None


if __name__ == "__main__":
    sys.exit(main())
