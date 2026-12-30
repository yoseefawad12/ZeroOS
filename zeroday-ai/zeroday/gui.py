"""ZERO//DAY AI window for ZeroOS: live log of what the agent does, with approval and stop."""
import json
import subprocess
import threading
from pathlib import Path

import gi
gi.require_version("Gtk", "3.0")
from gi.repository import GLib, Gtk, Gdk  # noqa: E402

from . import config  # noqa: E402
from .agent import Agent, evidence  # noqa: E402
from .audit import Audit  # noqa: E402
from .checks import run_checks  # noqa: E402
from .memory import Memory  # noqa: E402
from .providers import ProviderError, make_provider  # noqa: E402
from .server import ensure_server  # noqa: E402
from .tools import registry  # noqa: E402

CSS = b"""
window { background: #050d18; }
label { color: #d8efff; }
.title { font-size: 20pt; font-weight: bold; color: #19c8ff; letter-spacing: 2px; }
textview, textview text { background: #07111f; color: #d8efff; font-family: monospace; font-size: 10pt; }
entry { background: #07111f; color: #eafaff; border: 1px solid #19c8ff; padding: 8px; }
button { background: #0a1a2e; color: #d8efff; border: 1px solid #14597a; box-shadow: none; text-shadow: none; padding: 7px 12px; }
button:hover { border-color: #19c8ff; }
button:disabled { opacity: 0.45; }
"""


class Window(Gtk.Window):
    def __init__(self):
        super().__init__(title="ZERO//DAY AI")
        self.settings = config.load()
        self.busy = False
        self.set_default_size(820, 580)
        self.set_position(Gtk.WindowPosition.CENTER)
        self.set_border_width(14)
        keys = Gtk.AccelGroup()
        self.add_accel_group(keys)
        root = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10)
        self.add(root)

        head = Gtk.Box(spacing=12)
        title = Gtk.Label(label="ZERO//DAY AI")
        title.get_style_context().add_class("title")
        head.pack_start(title, False, False, 0)
        self.status = Gtk.Label(label="checking the model...")
        head.pack_end(self.status, False, False, 0)
        root.add(head)

        bar = Gtk.Box(spacing=8)
        self.buttons = []

        def button(text, handler, accel=None):
            widget = Gtk.Button(label=text)
            widget.connect("clicked", lambda _b: handler())
            if accel:
                key, mods = Gtk.accelerator_parse(accel)
                widget.add_accelerator("clicked", keys, key, mods, Gtk.AccelFlags.VISIBLE)
            bar.add(widget)
            return widget

        self.buttons.append(button("Security check (no model)", self.check, "<Control>k"))
        self.download = button("Download model", self.pull, "<Control>d")
        self.buttons.append(button("History", self.history))
        self.buttons.append(button("Verify audit log", self.verify))
        button("Stop", self.stop, "Escape")
        root.add(bar)

        self.view = Gtk.TextView(editable=False, cursor_visible=False, wrap_mode=Gtk.WrapMode.WORD_CHAR)
        self.view.set_left_margin(10)
        buffer = self.view.get_buffer()
        self.end = buffer.create_mark("end", buffer.get_end_iter(), False)  # stays at the end of the text
        scroll = Gtk.ScrolledWindow()
        scroll.add(self.view)
        root.pack_start(scroll, True, True, 0)

        line = Gtk.Box(spacing=8)
        self.entry = Gtk.Entry(placeholder_text="اكتب المهمة هنا / describe a task, then press Enter")
        self.entry.connect("activate", lambda _e: self.ask())
        line.pack_start(self.entry, True, True, 0)
        run = Gtk.Button(label="Run")
        run.connect("clicked", lambda _b: self.ask())
        line.add(run)
        self.buttons.append(run)
        root.add(line)
        self.write("Tools run as your user. Scans are limited to: " + ", ".join(self.settings.scope)
                   + "\nChanges to the system always ask first.\n")
        self.entry.grab_focus()
        threading.Thread(target=self.probe, daemon=True).start()

    # --- helpers (write() is safe to call from any thread) ---
    def write(self, text):
        def append():
            buffer = self.view.get_buffer()
            buffer.insert(buffer.get_end_iter(), text)
            self.view.scroll_mark_onscreen(self.end)
            return False
        GLib.idle_add(append)

    def set_status(self, text, ready=None):
        def update():
            self.status.set_text(text)
            if ready is not None:
                self.download.set_sensitive(not ready)
            return False
        GLib.idle_add(update)

    def background(self, job):
        if self.busy:
            self.write("\nA task is already running.\n")
            return
        self.busy = True
        for widget in self.buttons:
            widget.set_sensitive(False)

        def work():
            try:
                job()
            except Exception as error:  # show every failure instead of hanging the window
                self.write(f"\nERROR: {error}\n")
            GLib.idle_add(done)

        def done():
            self.busy = False
            for widget in self.buttons:
                widget.set_sensitive(True)
            return False

        threading.Thread(target=work, daemon=True).start()

    def probe(self):
        model = self.settings.model
        if not ensure_server(self.settings):
            self.set_status("model server is not available", False)
        elif model in make_provider(self.settings).models():
            self.set_status(f"● {model} ready", True)
        else:
            self.set_status(f"○ {model} is not downloaded", False)

    # --- actions ---
    def check(self):
        def job():
            self.write("\n== Security check ==\n")
            result = run_checks()
            for finding in result["findings"]:
                self.write(f"[{finding['severity']}] {finding['title']}\n    {finding['evidence']}\n    fix: {finding['fix']}\n")
            self.write(f"{len(result['findings'])} findings." + "".join("\nskipped " + s for s in result["skipped"]) + "\n")
        self.background(job)

    def pull(self):
        def job():
            if not ensure_server(self.settings):
                raise ProviderError("Ollama is not available")
            self.write(f"\nDownloading {self.settings.model} (needs internet)...\n")
            done = subprocess.run(["ollama", "pull", self.settings.model], capture_output=True, text=True,
                                  errors="replace")
            self.write("Download finished.\n" if done.returncode == 0 else f"Download failed: {done.stderr[-400:]}\n")
            self.probe()
        self.background(job)

    def approve(self, tool, argv):
        answer, ready = [False], threading.Event()

        def ask():
            dialog = Gtk.MessageDialog(transient_for=self, modal=True, buttons=Gtk.ButtonsType.YES_NO,
                                       message_type=Gtk.MessageType.WARNING, text=f"Allow {tool.name}?")
            dialog.format_secondary_text("This changes the system:\n" + " ".join(argv))
            dialog.set_default_response(Gtk.ResponseType.NO)
            answer[0] = dialog.run() == Gtk.ResponseType.YES
            dialog.destroy()
            ready.set()
            return False

        GLib.idle_add(ask)
        ready.wait()
        return answer[0]

    def ask(self):
        task = self.entry.get_text().strip()
        if not task or self.busy:
            return
        self.entry.set_text("")

        def job():
            self.write(f"\n> {task}\n")
            if not ensure_server(self.settings):
                raise ProviderError("Ollama is not available")
            memory = Memory(self.settings.data_dir)  # SQLite objects stay in the thread that made them

            def event(kind, text):
                if kind != "token":
                    self.write(f"  · {kind}: {text}\n")

            agent = Agent(self.settings, make_provider(self.settings), registry(memory), memory,
                          Audit(self.settings.data_dir), self.approve, event)
            result = agent.run(task)
            speed = result["stats"].get("tokens_per_s")
            self.write(f"\n{result['answer']}\n\n{evidence(result)}\nstatus: {result['status']}"
                       + (f" · {speed} tokens/s" if speed else "") + "\n")

        self.background(job)

    def stop(self):
        data = Path(self.settings.data_dir)
        data.mkdir(parents=True, exist_ok=True)
        (data / "STOP").touch()
        self.write("\nStop requested.\n")

    def history(self):
        def job():
            memory = Memory(self.settings.data_dir)
            rows = memory.recent()
            self.write("\n== History ==\n" + ("".join(f"#{r['id']} [{r['status']}] {r['prompt'][:80]}\n" for r in rows)
                                              or "no tasks yet\n"))
        self.background(job)

    def verify(self):
        intact, line = Audit(self.settings.data_dir).verify()
        self.write(f"\nAudit log: {'intact, ' + str(line) + ' entries' if intact else 'TAMPERED at line ' + str(line)}\n")


def main():
    css = Gtk.CssProvider()
    css.load_from_data(CSS)
    Gtk.StyleContext.add_provider_for_screen(Gdk.Screen.get_default(), css,
                                             Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
    window = Window()
    window.connect("destroy", Gtk.main_quit)
    window.show_all()
    Gtk.main()
