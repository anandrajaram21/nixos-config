class ConfigError(Exception):
    """The profile, overlay, or secrets are missing or inconsistent."""


class AlreadyRunning(Exception):
    """Another jobhunt process holds the state lock."""
