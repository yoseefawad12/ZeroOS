"""Model providers. Each returns {"content": str, "tool_calls": [{"name", "args"}], "stats": {}}."""
import json
import os
import urllib.error
import urllib.request


class ProviderError(RuntimeError):
    pass


def _post(url, payload, headers=None, timeout=600):
    request = urllib.request.Request(url, data=json.dumps(payload).encode(),
                                     headers={"Content-Type": "application/json", **(headers or {})})
    try:
        return urllib.request.urlopen(request, timeout=timeout)
    except urllib.error.HTTPError as error:
        raise ProviderError(f"{url} -> HTTP {error.code}: {error.read(300).decode(errors='replace')}") from None
    except (urllib.error.URLError, TimeoutError) as error:
        raise ProviderError(f"cannot reach {url}: {error}") from None


class OllamaProvider:
    def __init__(self, settings):
        self.base, self.model, self.context = settings.base_url.rstrip("/"), settings.model, settings.context

    def models(self):
        try:
            with urllib.request.urlopen(self.base + "/api/tags", timeout=5) as response:
                return [m["name"] for m in json.load(response).get("models", [])]
        except (urllib.error.URLError, TimeoutError, ValueError) as error:
            raise ProviderError(f"Ollama is not reachable at {self.base}: {error}") from None

    def chat(self, messages, tools, on_token=None):
        payload = {"model": self.model, "messages": messages, "tools": tools, "stream": True,
                   "think": False, "options": {"num_ctx": self.context, "temperature": 0.1}}
        content, calls, stats = [], [], {}
        with _post(self.base + "/api/chat", payload) as response:
            for line in response:
                chunk = json.loads(line)
                if "error" in chunk:
                    raise ProviderError(chunk["error"])
                message = chunk.get("message", {})
                if message.get("content"):
                    content.append(message["content"])
                    if on_token:
                        on_token(message["content"])
                for call in message.get("tool_calls") or []:
                    function = call["function"]
                    calls.append({"name": function["name"], "args": function.get("arguments") or {}})
                if chunk.get("done") and chunk.get("eval_duration"):
                    stats = {"tokens": chunk.get("eval_count", 0),
                             "tokens_per_s": round(chunk.get("eval_count", 0) / chunk["eval_duration"] * 1e9, 1)}
        return {"content": "".join(content), "tool_calls": calls, "stats": stats}


class OpenAICompatibleProvider:
    """Optional external provider. The key is read from ZERODAY_API_KEY and never stored."""

    def __init__(self, settings):
        self.base, self.model = settings.base_url.rstrip("/"), settings.model

    def models(self):
        return [self.model]

    def chat(self, messages, tools, on_token=None):
        wire = []
        pending = []
        for m in messages:
            if m.get("tool_calls"):
                pending = [f"call_{len(wire)}_{i}" for i in range(len(m["tool_calls"]))]
                wire.append({"role": "assistant", "content": m.get("content") or None, "tool_calls": [
                    {"id": pending[i], "type": "function", "function": {
                        "name": c["function"]["name"], "arguments": json.dumps(c["function"]["arguments"])}}
                    for i, c in enumerate(m["tool_calls"])]})
            elif m["role"] == "tool":
                wire.append({"role": "tool", "tool_call_id": pending.pop(0), "content": m["content"]})
            else:
                wire.append(m)
        headers = {"Authorization": "Bearer " + os.environ.get("ZERODAY_API_KEY", "")}
        with _post(self.base + "/v1/chat/completions",
                   {"model": self.model, "messages": wire, "tools": tools}, headers) as response:
            message = json.load(response)["choices"][0]["message"]
        calls = [{"name": c["function"]["name"], "args": json.loads(c["function"]["arguments"] or "{}")}
                 for c in message.get("tool_calls") or []]
        content = message.get("content") or ""
        if on_token and content:
            on_token(content)
        return {"content": content, "tool_calls": calls, "stats": {}}


def make_provider(settings):
    kinds = {"ollama": OllamaProvider, "openai": OpenAICompatibleProvider}
    if settings.provider not in kinds:
        raise ProviderError(f"unknown provider: {settings.provider}")
    return kinds[settings.provider](settings)
