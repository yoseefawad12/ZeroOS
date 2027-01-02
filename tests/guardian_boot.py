"""Verify the offline report on the live XFCE desktop, saving evidence for each step."""
import re
import socket
import time
from pathlib import Path

import remote_vm
from remote_vm import capture, key, qmp, sh


def main():
    remote_vm.REPORT = Path("report")
    with socket.socket(socket.AF_UNIX) as sock:
        sock.settimeout(30)
        sock.connect("qmp.sock")
        with sock.makefile("rw") as vm:
            vm.readline()
            qmp(vm, "qmp_capabilities")
            time.sleep(20)
            key(vm, "ret")
            time.sleep(130)
            capture(vm, "desktop")
            key(vm, "alt", "f2")
            time.sleep(4)
            # A large fixed terminal keeps the heading visible even on partial checks.
            for char in "xterm -hold -geometry 104x40 -e zeroday check --text":
                key(vm, remote_vm.KEYS.get(char, char))
            key(vm, "ret")
            for attempt in range(1, 11):
                time.sleep(15)
                image = capture(vm, f"check-{attempt}")
                sh("convert", str(image), "-resize", "200%", "-colorspace", "Gray", "check.png")
                text = sh("tesseract", "check.png", "stdout", "--psm", "11")
                image.with_suffix(".txt").write_text(text)
                if re.search(r"security\s+check", text, re.I) and re.search(r"findings", text, re.I):
                    print("Verified the security report inside the live session.")
                    qmp(vm, "quit")
                    return
            raise RuntimeError("Could not verify the report on screen. Inspect the desktop artifacts.")


if __name__ == "__main__":
    main()
