"""Tool registry. The model picks a name and arguments; the command line is built here, never by the model."""
import hashlib
import json
import os
import platform
import re
import shutil
import socket
import subprocess
from dataclasses import dataclass, field
from pathlib import Path

from .checks import model_report

MAX_OUTPUT = 6000
SECRET_PARTS = ("shadow", "gshadow", ".ssh", ".gnupg", "id_rsa", "id_ed25519", ".env", ".ghtok", "private")
NAME = r"[A-Za-z0-9][A-Za-z0-9@._+-]{0,80}"


class ToolError(ValueError):
    pass


@dataclass
class Tool:
    name: str
    description: str
    risk: str                      # read | scan | change
    run: object                    # callable(args) -> str, or None when argv is used
    params: dict = field(default_factory=dict)   # name -> (regex, description)
    argv: object = None            # callable(args) -> list[str]
    binary: str = ""

    def available(self):
        return not self.binary or shutil.which(self.binary) is not None

    def validate(self, args):
        if not isinstance(args, dict) or set(args) != set(self.params):
            raise ToolError(f"{self.name} takes exactly these arguments: {sorted(self.params) or 'none'}")
        for key, (pattern, _) in self.params.items():
            if not isinstance(args[key], str) or not re.fullmatch(pattern, args[key]):
                raise ToolError(f"invalid value for {key}")

    def schema(self):
        return {"type": "function", "function": {"name": self.name, "description": self.description, "parameters": {
            "type": "object", "required": sorted(self.params),
            "properties": {k: {"type": "string", "description": d} for k, (_, d) in self.params.items()}}}}

    def execute(self, args, timeout):
        self.validate(args)
        if self.argv is None:
            return 0, self.run(args)[:MAX_OUTPUT]
        try:
            done = subprocess.run(self.argv(args), capture_output=True, text=True, errors="replace",
                                  timeout=timeout, stdin=subprocess.DEVNULL, env={**os.environ, "LC_ALL": "C"})
        except subprocess.TimeoutExpired:
            return 124, f"timed out after {timeout}s"
        text = done.stdout + (("\n[stderr] " + done.stderr) if done.stderr.strip() else "")
        if len(text) > MAX_OUTPUT:
            text = text[:MAX_OUTPUT] + "\n[output truncated]"
        return done.returncode, text


def system_info(_args):
    info = {"os": platform.platform(), "machine": platform.machine(), "cpus": os.cpu_count(),
            "python": platform.python_version()}
    disk = shutil.disk_usage(Path.home())
    info["disk_free_gb"] = round(disk.free / 1e9, 1)
    try:
        memory = dict(r.split(":", 1) for r in Path("/proc/meminfo").read_text().splitlines())
        info["ram_total_gb"] = round(int(memory["MemTotal"].split()[0]) / 2**20, 1)
        info["ram_available_gb"] = round(int(memory["MemAvailable"].split()[0]) / 2**20, 1)
    except (OSError, KeyError):
        pass
    return json.dumps(info)


KNOWN_PORTS = {25: "smtp", 631: "printing (cups)", 5353: "mdns", 9050: "tor socks proxy", 11434: "ollama model server"}


def describe_sockets(text):
    """Turn `ss -tuln` output into lines with a service name and who can reach it, so the model never guesses."""
    rows = []
    for line in text.splitlines():
        parts = line.split()
        if len(parts) < 5 or parts[0] not in ("tcp", "udp"):
            continue
        address, _, port = parts[4].rpartition(":")
        if not port.isdigit():
            continue
        name = KNOWN_PORTS.get(int(port))
        if not name:
            try:
                name = socket.getservbyport(int(port), parts[0])
            except OSError:
                name = "unknown service"
        local = address.split("%")[0].strip("[]").startswith("127.") or address.startswith("[::1]")
        rows.append(f"{parts[0]} {port} {name} - {'this machine only' if local else 'open to the network unless a firewall blocks it'}")
    return "\n".join(sorted(set(rows))) or "no listening sockets"


def listening_ports(_args):
    done = subprocess.run(["ss", "-tuln"], capture_output=True, text=True, errors="replace", timeout=30,
                          env={**os.environ, "LC_ALL": "C"})
    return describe_sockets(done.stdout)


def _safe_file(text):
    path = Path(text).expanduser().resolve()
    lowered = str(path).lower()
    if any(part in lowered for part in SECRET_PARTS):
        raise ToolError("refused: this path may hold secrets")
    if not path.is_file():
        raise ToolError("not a regular file")
    return path


def file_hash(args):
    path = _safe_file(args["path"])
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(1 << 20), b""):
            digest.update(block)
    return f"sha256={digest.hexdigest()} size={path.stat().st_size} path={path}"


def registry(memory=None):
    path = {"path": (r"[^\x00\n-][^\x00\n]{0,400}", "path of a file")}
    package = {"package": (r"[a-z0-9][a-z0-9.+-]{1,80}", "Debian package name")}
    service = {"service": (NAME, "systemd unit name, for example ssh.service")}
    target = {"target": (r"[0-9a-fA-F:.]{2,45}(/[0-9]{1,3})?", "IP address or CIDR inside the allowed scope")}
    tools = [
        Tool("system_info", "OS, CPU, RAM and disk of this machine.", "read", system_info),
        Tool("security_check", "Run the built-in read-only security checks on this machine.", "read",
             lambda _a: model_report(MAX_OUTPUT)),
        Tool("list_processes", "Processes using the most CPU.", "read", None,
             argv=lambda _a: ["ps", "-eo", "pid,user,pcpu,pmem,comm", "--sort=-pcpu"], binary="ps"),
        Tool("listening_ports", "Open ports on this machine with service name and exposure.", "read",
             listening_ports, binary="ss"),
        Tool("failed_services", "systemd units that failed.", "read", None,
             argv=lambda _a: ["systemctl", "--failed", "--no-pager"], binary="systemctl"),
        Tool("recent_errors", "Last 40 error messages from the system journal.", "read", None,
             argv=lambda _a: ["journalctl", "-p", "err", "-n", "40", "--no-pager"], binary="journalctl"),
        Tool("package_version", "Installed version of a Debian package.", "read", None, package,
             argv=lambda a: ["dpkg-query", "-W", "--", a["package"]], binary="dpkg-query"),
        Tool("file_hash", "SHA-256 and size of a file. Does not execute it.", "read", file_hash, path),
        Tool("malware_scan", "Scan one file with ClamAV without executing it.", "read", None, path,
             argv=lambda a: ["clamscan", "--no-summary", "--", str(_safe_file(a["path"]))], binary="clamscan"),
        Tool("port_scan", "Nmap TCP scan of a host that is inside the allowed scope.", "scan", None, target,
             argv=lambda a: ["nmap", "-sT", "-sV", "-F", "--host-timeout", "120s"]
             + (["-6"] if ":" in a["target"] else []) + [a["target"]], binary="nmap"),
        Tool("restart_service", "Restart a systemd service. Changes the system: the user must approve.", "change",
             None, service, argv=lambda a: ["systemctl", "restart", "--", a["service"]], binary="systemctl"),
    ]
    if memory is not None:
        tools.append(Tool("search_memory", "Search findings and answers from earlier tasks.", "read",
                          lambda a: json.dumps(memory.search(a["query"]), ensure_ascii=False),
                          {"query": (r"[^\x00]{2,100}", "words to look for")}))
    profile = Path("/usr/share/zeroos/profile")
    if profile.is_file() and profile.read_text().strip() == "guardian":
        tools = [tool for tool in tools if tool.risk == "read"]
    return {tool.name: tool for tool in tools}
