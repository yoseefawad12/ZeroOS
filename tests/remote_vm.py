"""Drive a test VM step by step (used to test the installer). Commands come from cmd.txt on the `control`
branch; after each batch the screen is published to the `report-install` branch."""
import json, os, socket, subprocess, time

ISO = os.environ["ISO"]
RAM = os.environ.get("RAM", "4096")
KEYS = {" ": "spc", "-": "minus", ".": "dot", "/": "slash"}

def sh(*argv, **kw):
    return subprocess.run(argv, capture_output=True, text=True, **kw).stdout

def start(from_iso):
    if os.path.exists("qmp.sock"):
        os.remove("qmp.sock")
    argv = ["qemu-system-x86_64", "-enable-kvm", "-m", RAM, "-smp", "4", "-cpu", "host", "-vga", "std", "-usb",
            "-device", "usb-tablet", "-display", "none", "-drive", "file=disk.qcow2,if=virtio",
            "-qmp", "unix:qmp.sock,server,nowait", "-daemonize", "-pidfile", "vm.pid"]
    argv += ["-cdrom", ISO, "-boot", "d"] if from_iso else ["-boot", "c"]
    subprocess.run(argv, check=True)
    sock = socket.socket(socket.AF_UNIX)
    sock.connect("qmp.sock")
    stream = sock.makefile("rw")
    stream.readline()
    qmp(stream, "qmp_capabilities")
    return stream

def qmp(stream, cmd, **args):
    stream.write(json.dumps({"execute": cmd, "arguments": args}) + "\n")
    stream.flush()
    while True:
        reply = json.loads(stream.readline())
        if "return" in reply or "error" in reply:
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

def publish(stream, name, seq, note=""):
    qmp(stream, "screendump", filename=os.path.abspath("screen.ppm"))
    time.sleep(2)
    sh("convert", "screen.ppm", f"/tmp/rep/{name}.png")
    with open("/tmp/rep/ack.txt", "w") as f:
        f.write(f"{seq} {name} {time.strftime('%T')} {note}\n")
    sh("git", "-C", "/tmp/rep", "add", "-A")
    sh("git", "-C", "/tmp/rep", "commit", "-q", "--amend", "-m", "vm screen")
    sh("git", "-C", "/tmp/rep", "push", "-q", "-f", "origin", "HEAD:report-install")

vm = start(from_iso=True)
time.sleep(20)
key(vm, "ret")
time.sleep(110)
publish(vm, "live", 0, "booted live")
seq, deadline = 0, time.time() + 100 * 60
while time.time() < deadline:
    sh("git", "fetch", "-q", "origin", "+refs/heads/control:refs/remotes/origin/control")
    lines = sh("git", "show", "origin/control:cmd.txt").splitlines()
    if not lines or int(lines[0]) <= seq:
        time.sleep(5)
        continue
    seq, name = int(lines[0]), "screen"
    for line in lines[1:]:
        word, _, rest = line.partition(" ")
        if word == "click":
            click(vm, *map(int, rest.split()))
        elif word == "key":
            key(vm, *rest.split())
        elif word == "type":
            for ch in rest:
                key(vm, KEYS.get(ch, ch))
        elif word == "sleep":
            time.sleep(float(rest))
        elif word == "shot":
            name = rest
            publish(vm, name, seq, "partial")
        elif word == "disk":          # power off and boot from the installed disk only
            qmp(vm, "quit")
            time.sleep(5)
            vm = start(from_iso=False)
        elif word == "quit":
            publish(vm, "final", seq, "quit")
            qmp(vm, "quit")
            raise SystemExit(0)
    publish(vm, name, seq, "done")
