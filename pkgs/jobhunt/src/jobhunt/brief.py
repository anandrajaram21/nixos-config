from __future__ import annotations

from jobhunt.config import Config


def candidate_brief(
    config: Config,
    resume_text: str,
    projects: list[tuple[str, str]],
    *,
    resume_limit: int = 8000,
    project_limit: int = 2500,
) -> str:
    lines = [
        f"Name: {config.candidate.name}",
        f"Email: {config.candidate.email}",
        f"GitHub: https://github.com/{config.candidate.github}",
        f"Location: {config.candidate.location}",
        f"Years (approximate): {config.candidate.years_experience}",
        f"Headline: {config.candidate.headline}",
        f"Target roles: {', '.join(config.targets.roles)}",
        "",
        config.candidate.summary,
    ]
    if config.candidate.extra_notes:
        lines.extend(["", config.candidate.extra_notes])
    if config.experiences:
        lines.extend(["", "Experience notes from the profile:"])
        for item in config.experiences:
            focus = ", ".join(item.focus)
            also = ", ".join(item.also)
            lines.append(f"- {item.employer} ({item.duration}). {item.highlight}")
            if focus:
                lines.append(f"  Focus: {focus}.")
            if also:
                lines.append(f"  Also: {also}.")
    if resume_text:
        lines.extend(["", "Resume text:", _clip(resume_text, resume_limit)])
    if projects:
        lines.extend(["", "Project READMEs (fetched from GitHub, clipped):"])
        for repo, text in projects:
            lines.extend([f"## {repo}", _clip(text, project_limit), ""])
    return "\n".join(lines).strip()


def _clip(text: str, limit: int) -> str:
    text = text.strip()
    if len(text) <= limit:
        return text
    return text[:limit].rstrip() + "\n[clipped]"
