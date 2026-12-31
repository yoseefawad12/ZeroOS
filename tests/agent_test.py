"""In the booted ISO: open ZERO//DAY AI from the sidebar, run a check, download the model, give it a task."""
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
    time.sleep(0.15)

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
click(553, 758); time.sleep(12)          # dock: open a terminal
key("alt", "f9"); time.sleep(4); shot("minimized")
click(1004, 758); time.sleep(4); shot("restored")   # its taskbar button
key("alt", "f4"); time.sleep(4)
click(90, 146); time.sleep(15)          # sidebar: ZERO//DAY AI
key("ctrl", "k"); time.sleep(20); shot("check")
key("ctrl", "d"); time.sleep(260); shot("model")
for letter in "which tcp ports are listening on this machine":
    key("spc" if letter == " " else letter)
key("ret"); time.sleep(260); shot("answer")
key("alt", "f4"); time.sleep(4)
click(90, 177); time.sleep(12)          # sidebar: Tool Manager, first pack is selected
key("ctrl", "i"); time.sleep(4); shot("confirm")
key("ret"); time.sleep(150); shot("tools")
