"""Offline fixtures for the security report. No model or privileged commands."""
import io
import json
import stat
import unittest
from contextlib import redirect_stdout
from types import SimpleNamespace
from unittest.mock import patch

from zeroday import checks, cli
from zeroday.tools import MAX_OUTPUT, registry


class HostChecksTest(unittest.TestCase):
    def setUp(self):
        self.files = {
            "/sys/module/apparmor/parameters/enabled": "Y\n",
            "/etc/ufw/ufw.conf": "ENABLED=yes\n",
            "/etc/passwd": "root:x:0:0:root:/root:/bin/sh\n",
            "/etc/ssh/sshd_config": "PermitRootLogin no\n",
            "/proc/net/tcp": "sl local_address rem_address st\n",
            "/proc/net/tcp6": "sl local_address remote_address st\n",
        }
        self.enterContext(patch.object(checks.sys, "platform", "linux"))
        self.enterContext(patch.object(checks, "_read", side_effect=self.files.get))
        self.walk = self.enterContext(patch.object(checks.os, "walk", return_value=[]))
        self.output = self.enterContext(patch.object(checks, "_output", return_value=""))

    def test_complete_report(self):
        self.assertEqual(checks.run_checks(), {"findings": [], "skipped": []})

    def test_missing_files_are_reported_without_guessing(self):
        self.files.clear()
        report = checks.run_checks()
        self.assertEqual(report["findings"], [])
        reasons = "\n".join(report["skipped"])
        for check in ("AppArmor", "UFW", "/etc/passwd", "sshd_config", "/proc/net/tcp ", "/proc/net/tcp6"):
            self.assertIn(check, reasons)
        self.assertNotIn("not installed", reasons)

    def test_partial_linux_tables(self):
        self.files["/proc/net/tcp"] += ("0: 00000000:0016 00000000:0000 0A\n"
                                      "1: malformed\n2: 00000000:zzzz 00000000:0000 0A\n")
        self.files["/proc/net/tcp6"] += "0: " + "0" * 32 + ":01BB " + "0" * 32 + ":0000 0A\n"
        report = checks.run_checks()
        self.assertEqual(report["findings"][0]["evidence"], "TCP ports 22, 443")
        self.assertEqual(len(report["skipped"]), 1)
        self.assertIn("some rows", report["skipped"][0])

    def test_unreadable_directory_and_file_keep_other_evidence(self):
        def partial_walk(folder, onerror):
            onerror(PermissionError())
            return [(folder, [], ["gone", "public"])]

        self.walk.side_effect = partial_walk
        writable = SimpleNamespace(st_mode=stat.S_IFREG | stat.S_IWOTH)
        with patch.object(checks.os, "lstat", side_effect=[OSError(), writable]):
            report = checks.run_checks()
        self.assertEqual(len(report["skipped"]), 1)
        self.assertIn("permissions", report["skipped"][0])
        self.assertIn("public", report["findings"][0]["evidence"])

    def test_ufw_comments_ambiguity_and_boot_setting(self):
        for conf in ("# ENABLED=yes", "ENABLED=yes\nENABLED=no", "ENABLED=maybe"):
            self.files["/etc/ufw/ufw.conf"] = conf
            with self.subTest(conf=conf):
                result = checks.run_checks()
                self.assertEqual(result["findings"], [])
                self.assertIn("UFW", result["skipped"][0])
        self.files["/etc/ufw/ufw.conf"] = "# ENABLED=yes\nENABLED=no # local setting"
        self.assertIn("disabled at boot", checks.run_checks()["findings"][0]["title"])

    def test_global_ssh_and_partial_accounts(self):
        self.files["/etc/ssh/sshd_config"] = "Include conf.d/*\nPermitRootLogin=yes\nMatch User guest\n"
        self.files["/etc/passwd"] += "broken\nsecond:x:0:0::/:/bin/sh\n"
        report = checks.run_checks()
        self.assertEqual(len(report["skipped"]), 2)
        self.assertEqual([f["severity"] for f in report["findings"]], ["high", "high"])
        self.assertEqual(report["findings"][0]["evidence"], "second")
        self.files["/etc/ssh/sshd_config"] = "Match Address 127.0.0.1\nPermitRootLogin yes"
        self.assertEqual(len(checks.run_checks()["findings"]), 1)

    def test_failed_queries_each_have_a_reason(self):
        self.output.return_value = None
        reasons = checks.run_checks()["skipped"]
        self.assertEqual([s.split(":")[0] for s in reasons], ["sudo", "updates", "services"])

    def test_unsupported_system_never_attempts_linux_checks(self):
        with patch.object(checks.sys, "platform", "darwin"):
            report = checks.run_checks()
        self.output.assert_not_called()
        self.walk.assert_not_called()
        self.assertIn("Linux only", report["skipped"][0])


class ReportTest(unittest.TestCase):
    def setUp(self):
        self.report = {
            "findings": [{"title": "first", "severity": "info", "evidence": "detail", "fix": "review"},
                         {"title": "second", "severity": "high", "evidence": "detail", "fix": "review"}],
            "skipped": ["AppArmor: unavailable"],
        }

    def test_large_report_keeps_titles_and_skipped_checks(self):
        self.report["findings"][0]["evidence"] = "a" * (MAX_OUTPUT + 10)
        with patch.object(checks, "run_checks", return_value=self.report):
            text = checks.model_report(MAX_OUTPUT)
        self.assertLessEqual(len(text), MAX_OUTPUT)
        compact = json.loads(text)
        self.assertIn("zeroday check", compact["note"])
        self.assertEqual(compact["skipped"], self.report["skipped"])
        self.assertEqual(compact["findings"][1], {"title": "second", "severity": "high"})

    def test_guardian_registry_is_read_only(self):
        with patch("zeroday.tools.Path.is_file", return_value=True), \
             patch("zeroday.tools.Path.read_text", return_value="guardian\n"):
            tools = registry()
        self.assertIn("security_check", tools)
        self.assertEqual({tool.risk for tool in tools.values()}, {"read"})

    def test_check_default_json_and_text_work_without_model_or_database(self):
        with patch.object(cli, "run_checks", return_value=self.report), \
             patch.object(cli.config, "load", side_effect=AssertionError("unexpected settings access")), \
             patch.object(cli, "Memory", side_effect=AssertionError("unexpected database access")):
            with redirect_stdout(io.StringIO()) as output:
                self.assertEqual(cli.main(["check"]), 0)
            self.assertEqual(json.loads(output.getvalue()), self.report)
            with redirect_stdout(io.StringIO()) as output:
                self.assertEqual(cli.main(["check", "--text"]), 0)
        text = output.getvalue()
        self.assertIn("incomplete", text)
        self.assertIn("AppArmor: unavailable", text)
        self.assertLess(text.index("[high]"), text.index("[info]"))
