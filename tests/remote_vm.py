"""Manual installer test. Create control-install-<run_id>-<attempt> during the run.

Put a positive increasing sequence number on line 1 of cmd.txt, then one command
per line (click X Y, key KEY..., type TEXT, test-pass, sleep S, shot NAME, disk, quit).
Use test-pass to fill a temporary password generated inside the runner.
Use disposable test data. Review each preview before sending the next batch.
After 'disk' starts QEMU without the ISO, wait for a login screen or desktop.
Confirm the last reviewed preview in a new batch with only 'confirm-boot N',
where N is the reviewed sequence number. 'quit' aborts the test.
"""
import json
import os
import re
import secrets
import socket
import subprocess
import time
from pathlib import Path

REPORT = Path("install-report")
KEYS = {" ": "spc", "-": "minus", ".": "dot", "/": "slash"}


def sh(*argv):
    return subprocess.run(argv, stdout=subprocess.PIPE, text=True, timeout=60, check=True).stdout


def start(from_iso):
    if os.path.exists("qmp.sock"):
        os.remove("qmp.sock")
    argv = ["qemu-system-x86_64", "-enable-kvm", "-m", "4096", "-smp", "4", "-cpu", "host", "-vga", "std", "-usb",
            "-device", "usb-tablet", "-display", "none", "-nic", "none",
            "-drive", "file=disk.qcow2,format=qcow2,if=virtio",
            "-qmp", "unix:qmp.sock,server,nowait", "-daemonize", "-pidfile", "vm.pid"]
    if from_iso:
        iso, = Path("image").glob("*.iso")
        argv += ["-cdrom", str(iso.resolve()), "-boot", "d"]
    else:
        argv += ["-boot", "c"]
    subprocess.run(argv, check=True)
    sock = socket.socket(socket.AF_UNIX)
    sock.settimeout(30)
    sock.connect("qmp.sock")
    stream = sock.makefile("rw")
    stream.readline()
    qmp(stream, "qmp_capabilities")
    if not from_iso:
        verify_disk_only(qmp(stream, "query-block")["return"])
    return stream


def verify_disk_only(blocks):
    """Require the disposable disk to be the only inserted medium on the second boot."""
    devices = [d["inserted"] for d in blocks if d.get("inserted")]
    if (len(devices) != 1 or devices[0].get("drv") != "qcow2" or
            Path(devices[0].get("file", "")).resolve() != Path("disk.qcow2").resolve()):
        raise RuntimeError("The VM must boot from the test disk alone")
    (REPORT / "disk-boot.json").write_text(json.dumps({
        "only_inserted_medium": "disk.qcow2", "format": "qcow2", "network": "none",
        "ram_mib": 4096, "build_run_id": os.environ.get("BUILD_RUN_ID"),
    }, indent=2))


def qmp(stream, cmd, **args):
    stream.write(json.dumps({"execute": cmd, "arguments": args}) + "\n")
    stream.flush()
    while True:
        reply = json.loads(stream.readline())
        if "error" in reply:
            raise RuntimeError(f"QMP {cmd} failed: {reply['error']}")
        if "return" in reply:
            return reply


def key(stream, *names):
    qmp(stream, "send-key", keys=[{"type": "qcode", "data": n} for n in names])
    time.sleep(0.2)


def click(stream, x, y):
    qmp(stream, "input-send-event", events=[{"type": "abs", "data": {"axis": "x", "value": x * 32767 // 1280}},
                                            {"type": "abs", "data": {"axis": "y", "value": y * 32767 // 800}}])
    time.sleep(0.6)
    for down in (True, False):
        qmp(stream, "input-send-event", events=[{"type": "btn", "data": {"down": down, "button": "left"}}])
        time.sleep(0.2)


def capture(stream, name):
    if not re.fullmatch(r"[a-zA-Z0-9_-]{1,100}", name):
        raise ValueError("Invalid screenshot name")
    image = REPORT / f"{name}.png"
    ppm = Path("screen.ppm")
    ppm.unlink(missing_ok=True)
    qmp(stream, "screendump", filename=str(ppm.resolve()))
    sh("convert", str(ppm), str(image))
    return image


def publish(stream, seq, stage, shots=()):
    image = capture(stream, f"{seq}-{stage}")
    ack = REPORT / "ack.txt"
    ack.write_text(f"{seq} {stage} {image.name}\n")
    uploader = Path(os.environ["RUNNER_TEMP"]) / "preview/upload.mjs"
    name = f"install-preview-{os.environ['GITHUB_RUN_ATTEMPT']}-{seq}"
    subprocess.run([os.environ["PREVIEW_NODE"], uploader, name, image, ack, *shots], timeout=120, check=True)
    return image


def read_batch(branch, previous):
    ref = f"refs/heads/{branch}"
    if not sh("git", "ls-remote", "--heads", "origin", ref).strip():
        return None
    sh("git", "fetch", "-q", "--no-tags", "--depth=1", "origin", ref)
    if not sh("git", "ls-tree", "--name-only", "FETCH_HEAD", "--", "cmd.txt").strip():
        return None
    lines = sh("git", "show", "FETCH_HEAD:cmd.txt").splitlines()
    if not lines or not lines[0].isdigit():
        raise ValueError("cmd.txt must begin with a sequence number")
    seq = int(lines[0])
    return (seq, lines[1:]) if seq > previous else None


def drive(vm, branch, deadline):
    seq, disk_image = 0, None
    test_password = "v" + secrets.token_hex(10) + "7"
    while time.monotonic() < deadline:
        batch = read_batch(branch, seq)
        if batch is None:
            time.sleep(5)
            continue
        previous = seq
        seq, commands = batch
        if commands == [f"confirm-boot {previous}"] and disk_image is not None:
            if int(sh("identify", "-format", "%k", str(disk_image))) < 2:
                raise ValueError("Cannot confirm a blank disk screenshot")
            if time.monotonic() >= deadline:
                break
            qmp(vm, "quit")
            (REPORT / "ack.txt").write_text(f"{seq} confirmed disk boot using {disk_image.name}\n")
            return
        shots = []
        from_disk = disk_image is not None
        for line in commands:
            remaining = deadline - time.monotonic()
            if remaining <= 0:
                raise TimeoutError("Installer deadline reached")
            word, _, rest = line.partition(" ")
            if word == "click":
                click(vm, *map(int, rest.split()))
            elif word == "key":
                key(vm, *rest.split())
            elif word == "type":
                for ch in rest:
                    key(vm, KEYS.get(ch, ch))
            elif line == "test-pass":
                for ch in test_password:
                    key(vm, ch)
            elif word == "sleep":
                if float(rest) >= remaining:
                    raise TimeoutError("Wait exceeds the installer deadline")
                time.sleep(float(rest))
            elif word == "shot":
                shots.append(capture(vm, f"{seq}-{len(shots)}-{rest}"))
            elif line == "disk":
                qmp(vm, "quit")
                time.sleep(5)
                vm = start(from_iso=False)
                from_disk = True
            elif line == "quit":
                capture(vm, f"{seq}-aborted")
                qmp(vm, "quit")
                raise RuntimeError("Installer test aborted without confirming disk boot")
            else:
                raise ValueError("Invalid command or missing prior disk-only preview for confirm-boot")
        image = publish(vm, seq, "disk" if from_disk else "live", shots)
        disk_image = image if from_disk else None
    raise TimeoutError("No confirmation of a disk-only boot before the installer deadline")


def main():
    branch = f"control-install-{os.environ['GITHUB_RUN_ID']}-{os.environ['GITHUB_RUN_ATTEMPT']}"
    print(f"Waiting for numbered batches in {branch}/cmd.txt. Use only disposable test data.")
    print("Inspect a disk-only preview, then send 'confirm-boot N' for that sequence in the next batch.")
    REPORT.mkdir()
    vm = start(from_iso=True)
    time.sleep(20)
    key(vm, "ret")
    time.sleep(110)
    publish(vm, 0, "live")
    drive(vm, branch, time.monotonic() + 100 * 60)


if __name__ == "__main__":
    main()
