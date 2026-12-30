"""SQLite task history: searchable, deletable, exportable."""
import json
import sqlite3
import time
from pathlib import Path


class Memory:
    def __init__(self, data_dir):
        Path(data_dir).mkdir(parents=True, exist_ok=True, mode=0o700)
        self.db = sqlite3.connect(Path(data_dir) / "memory.db")
        self.db.executescript("""
            CREATE TABLE IF NOT EXISTS tasks(id INTEGER PRIMARY KEY, created REAL, prompt TEXT,
                status TEXT, answer TEXT, calls TEXT);
        """)

    def save(self, prompt, status, answer, calls):
        with self.db:
            cursor = self.db.execute("INSERT INTO tasks(created,prompt,status,answer,calls) VALUES(?,?,?,?,?)",
                                     (time.time(), prompt, status, answer, json.dumps(calls, ensure_ascii=False)))
        return cursor.lastrowid

    def _rows(self, where="", values=()):
        query = f"SELECT id,created,prompt,status,answer,calls FROM tasks {where} ORDER BY id DESC"
        return [dict(zip(("id", "created", "prompt", "status", "answer", "calls"), (*r[:5], json.loads(r[5]))))
                for r in self.db.execute(query, values)]

    def recent(self, limit=20):
        return self._rows()[:limit]

    def search(self, words, limit=5):
        like = f"%{words}%"
        found = self._rows("WHERE prompt LIKE ? OR answer LIKE ? OR calls LIKE ?", (like, like, like))[:limit]
        # earlier model answers are recollections, not proven facts
        return [{"task": r["id"], "prompt": r["prompt"], "status": r["status"], "unverified_answer": r["answer"][:800]}
                for r in found]

    def delete(self, task_id):
        with self.db:
            return self.db.execute("DELETE FROM tasks WHERE id=?", (task_id,)).rowcount == 1

    def export(self):
        return json.dumps(self._rows(), ensure_ascii=False, indent=2)
