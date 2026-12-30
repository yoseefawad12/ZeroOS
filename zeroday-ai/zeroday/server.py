"""Start the local Ollama server on demand, as the current user. Nothing runs until the agent is used."""
import os
import shutil
import subprocess
import time
from pathlib import Path
from urllib.parse import urlparse

from .providers import OllamaProvider, ProviderError


def ensure_server(settings, wait=30):
    """Return True when the model server answers. Only ever starts a server bound to this machine."""
    if settings.provider != "ollama":
        return True
    provider = OllamaProvider(settings)
    try:
        provider.models()
        return True
    except ProviderError:
        pass
    url = urlparse(settings.base_url)
    if url.hostname not in ("127.0.0.1", "localhost") or not shutil.which("ollama"):
        return False
    Path(settings.data_dir).mkdir(parents=True, exist_ok=True)
    with open(Path(settings.data_dir) / "ollama.log", "ab") as log:
        subprocess.Popen(["ollama", "serve"], stdout=log, stderr=log, start_new_session=True,
                         env={**os.environ, "OLLAMA_HOST": f"127.0.0.1:{url.port or 11434}"})
    for _ in range(wait * 2):
        try:
            provider.models()
            return True
        except ProviderError:
            time.sleep(0.5)
    return False
