"""Command line front end."""
import argparse
import json
import sys
from pathlib import Path

from . import __version__, config
from .agent import Agent, evidence
from .audit import Audit
from .checks import format_report, run_checks
from .memory import Memory
from .providers import ProviderError, make_provider
from .server import ensure_server
from .tools import registry


def ask_approval(tool, argv):
    if not sys.stdin.isatty():
        return False
    print(f"\nAPPROVAL NEEDED ({tool.name})\n  command: {' '.join(argv)}")
    return input("  run it? type yes: ").strip().lower() == "yes"


def main(argv=None):
    parser = argparse.ArgumentParser(prog="zeroday", description="ZERO//DAY AI " + __version__)
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("doctor", help="check model server, model and tools")
    sub.add_parser("tools", help="list registered tools")
    check = sub.add_parser("check", help="security checks without any AI model")
    check.add_argument("--text", action="store_true", help="display a readable summary instead of JSON")
    sub.add_parser("ask", help="run one task").add_argument("task", nargs="+")
    sub.add_parser("chat", help="interactive session")
    sub.add_parser("history", help="past tasks")
    sub.add_parser("forget", help="delete a task from memory").add_argument("id", type=int)
    sub.add_parser("export", help="export memory as JSON")
    sub.add_parser("audit", help="verify the audit log")
    sub.add_parser("stop", help="stop the running task")
    args = parser.parse_args(argv)
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(errors="replace")
    if args.command == "check":
        report = run_checks()
        print(format_report(report) if args.text else json.dumps(report, indent=2, ensure_ascii=False))
        return 0

    settings = config.load()
    memory, audit = Memory(settings.data_dir), Audit(settings.data_dir)
    tools = registry(memory)

    if args.command == "doctor":
        print(f"model: {settings.model} ({settings.provider} at {settings.base_url})")
        print("scope:", ", ".join(settings.scope))
        print("tools missing:", ", ".join(n for n, t in tools.items() if not t.available()) or "none")
        ensure_server(settings)
        try:
            installed = make_provider(settings).models()
        except ProviderError as error:
            print("model server: NOT READY -", error)
            return 1
        ready = settings.model in installed
        print("model server: ready" if ready else f"model not downloaded, run: ollama pull {settings.model}")
        return 0 if ready else 1
    if args.command == "tools":
        for tool in tools.values():
            print(f"{tool.name:16} {tool.risk:6} {'ok' if tool.available() else 'missing':7} {tool.description}")
    elif args.command in ("ask", "chat"):
        agent = Agent(settings, make_provider(settings), tools, memory, audit, ask_approval,
                      lambda kind, text: kind != "token" and print(f"  · {kind}: {text}", flush=True))
        ensure_server(settings)
        while True:
            task = " ".join(args.task) if args.command == "ask" else input("zeroday> ").strip()
            if task in ("exit", "quit"):
                break
            if task:
                result = agent.run(task)
                speed = result["stats"].get("tokens_per_s")
                print(f"\n{result['answer']}\n\n{evidence(result)}\nstatus: {result['status']}"
                      + (f" · {speed} tokens/s" if speed else ""))
            if args.command == "ask":
                return 0 if result["status"] == "answered" else 1
    elif args.command == "history":
        for row in memory.recent():
            print(f"#{row['id']} [{row['status']}] {row['prompt'][:90]}")
    elif args.command == "forget":
        print("deleted" if memory.delete(args.id) else "no such task")
    elif args.command == "export":
        print(memory.export())
    elif args.command == "audit":
        intact, line = audit.verify()
        print(f"intact, {line} entries" if intact else f"TAMPERED at line {line}")
        return 0 if intact else 1
    elif args.command == "stop":
        (Path(settings.data_dir) / "STOP").touch()
        print("stop requested: the task stops before its next step")
    return 0
