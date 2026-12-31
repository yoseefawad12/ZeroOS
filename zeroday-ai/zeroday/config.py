"""Settings: defaults, then an optional JSON file, then environment variables."""
import json
import os
from dataclasses import dataclass, field, fields
from pathlib import Path


def total_ram_gb():
    try:
        return os.sysconf("SC_PAGE_SIZE") * os.sysconf("SC_PHYS_PAGES") / 2**30
    except (ValueError, OSError, AttributeError):
        return 8.0  # Windows has no sysconf; assume the reference laptop


def default_model(ram_gb, live=False):
    """A live session keeps downloaded models in RAM, so it needs more headroom for the bigger one."""
    if ram_gb < 6 or (live and ram_gb < 7):
        return "qwen3.5:0.8b"
    return "qwen3.5:2b" if ram_gb < 12 else "qwen3.5:4b"


@dataclass
class Settings:
    provider: str = "ollama"            # "ollama" or "openai" (any compatible endpoint)
    base_url: str = "http://127.0.0.1:11434"
    model: str = field(default_factory=lambda: default_model(total_ram_gb(), os.path.exists("/run/live")))
    context: int = 8192
    max_steps: int = 8                  # model turns per task
    max_tool_calls: int = 12
    tool_timeout: int = 180
    scope: list = field(default_factory=lambda: ["127.0.0.0/8", "::1/128"])  # hosts that may be scanned
    data_dir: str = str(Path.home() / ".local" / "share" / "zeroday")


def load(path=None):
    path = Path(path or os.environ.get("ZERODAY_CONFIG", Path.home() / ".config" / "zeroday" / "config.json"))
    values = {}
    if path.is_file():
        values = json.loads(path.read_text(encoding="utf-8"))
    known = {f.name for f in fields(Settings)}
    unknown = set(values) - known
    if unknown:
        raise ValueError(f"unknown settings in {path}: {', '.join(sorted(unknown))}")
    for name in ("provider", "base_url", "model", "data_dir"):
        env = os.environ.get("ZERODAY_" + name.upper())
        if env:
            values[name] = env
    return Settings(**values)
