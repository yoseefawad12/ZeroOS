"""Offline tests for the installer controller. No VM, Git remote or Actions runtime."""
import tempfile
import unittest
from pathlib import Path
from unittest.mock import Mock, patch

if __package__:
    from . import remote_vm as vm
else:
    import remote_vm as vm


class InstallerTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.enterContext(patch.object(vm, "REPORT", Path(tmp.name)))
        self.enterContext(patch.object(vm.time, "sleep"))
        for name in ("qmp", "capture", "start", "publish", "sh"):
            self.enterContext(patch.object(vm, name))
        vm.publish.return_value = vm.REPORT / "2-disk.png"
        vm.sh.return_value = "256"

    def run_batches(self, *batches):
        with patch.object(vm, "read_batch", side_effect=batches):
            vm.drive("live", "control-install-10-1", float("inf"))

    def test_confirm_latest_reviewed_disk_screen(self):
        self.run_batches((1, ["disk"]), (2, ["sleep 30"]), (3, ["confirm-boot 2"]))
        vm.start.assert_called_once_with(from_iso=False)
        vm.publish.assert_called_with(vm.start.return_value, 2, "disk", [])
        self.assertIn("confirmed disk boot using 2-disk.png", (vm.REPORT / "ack.txt").read_text())

    def test_reject_live_same_batch_or_stale_confirmation(self):
        for batches in ([(1, ["confirm-boot 0"])], [(1, ["disk", "confirm-boot 1"])],
                        [(1, ["disk"]), (2, ["sleep 1"]), (3, ["confirm-boot 1"])]):
            with self.subTest(batches=batches), self.assertRaises(ValueError):
                self.run_batches(*batches)

    def test_blank_disk_screen(self):
        vm.sh.return_value = "1"
        with self.assertRaisesRegex(ValueError, "blank"):
            self.run_batches((2, ["disk"]), (3, ["confirm-boot 2"]))

    def test_require_the_installed_disk_and_no_other_boot_medium(self):
        disk = {"inserted": {"drv": "qcow2", "file": "disk.qcow2"}}
        cd = {"inserted": {"drv": "raw", "file": "live.iso"}}
        for devices in ([], [cd], [disk, cd], [{"inserted": {"drv": "qcow2", "file": "other.qcow2"}}]):
            with self.subTest(devices=devices), self.assertRaises(RuntimeError):
                vm.verify_disk_only(devices)
        vm.verify_disk_only([disk, {"removable": True}])
        self.assertIn("disk.qcow2", (vm.REPORT / "disk-boot.json").read_text())

    def test_disposable_password_is_reused_within_one_session(self):
        with patch.object(vm, "key") as key, patch.object(vm.secrets, "token_hex", return_value="abc123"):
            self.run_batches((1, ["test-pass", "test-pass"]), (2, ["disk"]), (3, ["confirm-boot 2"]))
        self.assertEqual("".join(c.args[1] for c in key.call_args_list), "vabc1237" * 2)

    def test_abort_and_timeout_fail(self):
        with self.assertRaisesRegex(RuntimeError, "aborted"):
            self.run_batches((1, ["quit"]))
        with self.assertRaises(TimeoutError):
            vm.drive("live", "control-install-10-1", 0)
        with patch.object(vm, "read_batch", return_value=(1, ["sleep 300"])), self.assertRaises(TimeoutError):
            vm.drive("live", "control-install-10-1", vm.time.monotonic() + 60)

    def test_wait_for_new_batch_on_this_attempt_only(self):
        branch = "control-install-10-2"
        vm.sh.return_value = ""
        self.assertIsNone(vm.read_batch(branch, 0))
        vm.sh.assert_called_once_with("git", "ls-remote", "--heads", "origin", f"refs/heads/{branch}")
        vm.sh.side_effect = ["ref", "", "cmd.txt", "4\nquit\n"]
        self.assertIsNone(vm.read_batch(branch, 4))


class DeviceTest(unittest.TestCase):
    def test_qmp_errors_propagate(self):
        stream = Mock()
        stream.readline.side_effect = ['{"event": "RESET"}', '{"error": {"desc": "no display"}}']
        with self.assertRaisesRegex(RuntimeError, "no display"):
            vm.qmp(stream, "screendump")

    def test_invalid_screenshot_name(self):
        with self.assertRaises(ValueError):
            vm.capture(None, "2-1-../outside")
