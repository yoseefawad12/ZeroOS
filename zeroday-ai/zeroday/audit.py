"""Append-only JSONL audit log. Each line carries the hash of the previous one, so edits are detectable.
This detects tampering; it does not stop an attacker who can rewrite the whole file."""
import hashlib
import json
import time
from pathlib import Path


class Audit:
    def __init__(self, data_dir):
        Path(data_dir).mkdir(parents=True, exist_ok=True, mode=0o700)
        self.path = Path(data_dir) / "audit.jsonl"

    @staticmethod
    def _hash(entry):
        return hashlib.sha256(json.dumps(entry, sort_keys=True, ensure_ascii=False).encode()).hexdigest()

    def write(self, kind, **data):
        lines = self.path.read_text(encoding="utf-8").splitlines() if self.path.exists() else []
        entry = {"time": time.time(), "kind": kind, "data": data,
                 "previous": json.loads(lines[-1])["hash"] if lines else ""}
        entry["hash"] = self._hash(entry)
        with self.path.open("a", encoding="utf-8") as handle:
            handle.write(json.dumps(entry, ensure_ascii=False) + "\n")

    def verify(self):
        previous = ""
        lines = self.path.read_text(encoding="utf-8").splitlines() if self.path.exists() else []
        for number, line in enumerate(lines, 1):
            entry = json.loads(line)
            claimed = entry.pop("hash")
            if entry["previous"] != previous or self._hash(entry) != claimed:
                return False, number
            previous = claimed
        return True, len(lines)
