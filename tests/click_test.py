"""Drive a booted ZeroOS VM through QMP: open a tool from the sidebar, then the Dashboard."""
import json, os, socket, time

s = socket.socket(socket.AF_UNIX)
s.connect("qmp.sock")
io = s.makefile("rw")
io.readline()

def qmp(cmd, **args):
    io.write(json.dumps({"execute": cmd, "arguments": args}) + "\n")
    io.flush()
    while True:
        reply = json.loads(io.readline())
        if "return" in reply or "error" in reply:
            return reply

def key(*names):
    qmp("send-key", keys=[{"type": "qcode", "data": n} for n in names])

def click(x, y):
    qmp("input-send-event", events=[{"type": "abs", "data": {"axis": "x", "value": x * 32767 // 1280}},
                                    {"type": "abs", "data": {"axis": "y", "value": y * 32767 // 800}}])
    time.sleep(1)
    for down in (True, False):
        qmp("input-send-event", events=[{"type": "btn", "data": {"down": down, "button": "left"}}])
        time.sleep(0.2)

def shot(name):
    qmp("screendump", filename=os.path.abspath(name + ".ppm"))
    time.sleep(3)

qmp("qmp_capabilities")
time.sleep(20); key("ret"); time.sleep(130)
click(112, 178); time.sleep(3); shot("flyout")
click(285, 204); time.sleep(10); shot("tool")
key("alt", "f4"); time.sleep(4)
click(80, 116); time.sleep(10); shot("hub")
