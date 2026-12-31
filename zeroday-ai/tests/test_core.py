import json
import os
import tempfile
import unittest
from pathlib import Path

from zeroday.agent import Agent, evidence
from zeroday.audit import Audit
from zeroday.checks import exposed_ports
from zeroday.config import Settings, default_model
from zeroday.memory import Memory
from zeroday.policy import decide, in_scope
from zeroday.tools import Tool, ToolError, describe_sockets, registry


class Scripted:
    """Stands in for a model: replays fixed replies, so the safety rules are tested without one."""

    def __init__(self, *replies):
        self.replies, self.seen = list(replies), []

    def chat(self, messages, tools, on_token=None):
        self.seen.append(json.loads(json.dumps(messages)))
        reply = self.replies.pop(0) if self.replies else {"content": "done", "tool_calls": []}
        return {"stats": {}, "content": "", "tool_calls": [], **reply}


def call(name, **args):
    return {"tool_calls": [{"name": name, "args": args}]}


class CoreTest(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.settings = Settings(data_dir=self.dir.name, model="test")
        self.memory, self.audit = Memory(self.dir.name), Audit(self.dir.name)
        self.changed = []
        self.tools = registry(self.memory)
        self.tools["fake_change"] = Tool("fake_change", "test", "change", lambda a: self.changed.append(1) or "x",
                                         argv=None)
        self.tools["fake_change"].argv = None

    def tearDown(self):
        self.memory.db.close()
        self.dir.cleanup()

    def agent(self, *replies, **kwargs):
        model = Scripted(*replies)
        return Agent(self.settings, model, self.tools, self.memory, self.audit, **kwargs), model

    def test_scope(self):
        scope = ["127.0.0.0/8", "::1/128"]
        self.assertTrue(in_scope("127.0.0.1", scope))
        self.assertTrue(in_scope("::1", scope))
        for outside in ("8.8.8.8", "0.0.0.0/0", "127.0.0.0/7", "example.com", ""):
            self.assertFalse(in_scope(outside, scope), outside)

    def test_injection_is_rejected(self):
        for bad in ("127.0.0.1; rm -rf /", "-oN/tmp/x", "$(id)", "127.0.0.1 8.8.8.8"):
            with self.assertRaises(ToolError):
                self.tools["port_scan"].validate({"target": bad})
        with self.assertRaises(ToolError):
            self.tools["restart_service"].validate({"service": "--now"})
        with self.assertRaises(ToolError):
            self.tools["system_info"].validate({"cmd": "id"})

    def test_secrets_are_not_readable(self):
        secret = Path(self.dir.name) / "id_rsa"
        secret.write_text("key")
        with self.assertRaises(ToolError):
            self.tools["file_hash"].execute({"path": str(secret)}, 5)

    def test_tool_runs_and_answer_carries_evidence(self):
        agent, model = self.agent(call("system_info"), {"content": "fine"})
        result = agent.run("look")
        self.assertEqual((result["status"], result["calls"][0]["status"]), ("answered", "ok"))
        self.assertIn("<tool_output status=ok>", model.seen[1][-1]["content"])
        self.assertIn("system_info", evidence(result))

    def test_evidence_shows_real_severity(self):
        self.tools["security_check"].run = lambda a: json.dumps({"findings": [{"severity": "info", "title": "ports"}]})
        agent, _ = self.agent(call("security_check"), {"content": "CRITICAL!"})
        self.assertIn("info: ports", evidence(agent.run("check")))

    def test_loopback_scan_is_qualified(self):
        rows = {"calls": [{"tool": "port_scan", "args": {"target": "127.0.0.1"}, "status": "ok"}]}
        self.assertIn("does not show whether", evidence(rows))

    def test_ports_are_named_by_the_program(self):
        text = describe_sockets("tcp LISTEN 0 5 127.0.0.1:11434 0.0.0.0:*\ntcp LISTEN 0 5 0.0.0.0:25 0.0.0.0:*\n")
        self.assertIn("11434 ollama model server - this machine only", text)
        self.assertIn("25 smtp - open to the network", text)

    def test_out_of_scope_scan_is_denied(self):
        self.tools["port_scan"].binary = ""
        self.tools["port_scan"].argv = lambda a: self.fail("must never build the command")
        agent, _ = self.agent(call("port_scan", target="8.8.8.8"), {"content": "denied"})
        self.assertEqual(agent.run("scan")["calls"][0]["status"], "denied")

    def test_change_needs_approval(self):
        agent, _ = self.agent(call("fake_change"), {"content": "ok"})
        self.assertEqual(agent.run("change")["calls"][0]["status"], "denied")
        self.assertEqual(self.changed, [])
        tool = self.tools["restart_service"]
        self.assertFalse(decide(tool, {"service": "ssh"}, [], None)[0])
        self.assertTrue(decide(tool, {"service": "ssh"}, [], lambda t, argv: True)[0])

    def test_loops_are_bounded(self):
        self.settings.max_steps = 4
        agent, _ = self.agent(*[call("system_info")] * 10)
        result = agent.run("loop")
        self.assertEqual(result["status"], "limit")
        self.assertEqual([c["status"] for c in result["calls"]], ["ok", "skipped", "skipped", "skipped"])

    def test_stop_file(self):
        agent, _ = self.agent(call("system_info"), {"content": "never"})
        agent.on_event = lambda kind, text: agent.stop_file.touch()
        self.assertEqual(agent.run("stop me")["status"], "stopped")

    def test_memory_search_export_delete(self):
        agent, _ = self.agent({"content": "port 22 open"})
        task = agent.run("check ssh")["id"]
        self.assertEqual(self.memory.search("ssh")[0]["task"], task)
        self.assertIn("port 22 open", self.memory.export())
        self.assertTrue(self.memory.delete(task))
        self.assertEqual(self.memory.search("ssh"), [])

    def test_audit_detects_edits(self):
        self.audit.write("a", n=1)
        self.audit.write("b", n=2)
        self.assertEqual(self.audit.verify(), (True, 2))
        self.audit.path.write_text(self.audit.path.read_text().replace('"n": 1', '"n": 9'))
        self.assertEqual(self.audit.verify(), (False, 1))

    @unittest.skipUnless(os.name == "posix", "reads Linux /proc format")
    def test_exposed_ports(self):
        table = Path(self.dir.name) / "tcp"
        table.write_text("header\n 0: 00000000:0016 00000000:0000 0A\n 1: 0100007F:1F90 00000000:0000 0A\n")
        self.assertEqual(exposed_ports((str(table),)), [22])

    def test_model_fits_memory(self):
        self.assertEqual(default_model(4), "qwen3.5:0.8b")
        self.assertEqual(default_model(6.5, live=True), "qwen3.5:0.8b")
        self.assertEqual(default_model(7.8, live=True), "qwen3.5:2b")
        self.assertEqual(default_model(7.6), "qwen3.5:2b")
        self.assertEqual(default_model(16), "qwen3.5:4b")


if __name__ == "__main__":
    unittest.main()
