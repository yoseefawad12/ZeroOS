"""Deterministic, read-only host checks. They need no AI model."""
import os
import shutil
import stat
import subprocess
from pathlib import Path


def _output(argv, timeout=60):
    if not shutil.which(argv[0]):
        return None
    try:
        return subprocess.run(argv, capture_output=True, text=True, errors="replace", timeout=timeout,
                              env={**os.environ, "LC_ALL": "C"}).stdout
    except (OSError, subprocess.TimeoutExpired):
        return None


def _read(path):
    try:
        return Path(path).read_text(errors="replace")
    except OSError:
        return None


def exposed_ports(tables=("/proc/net/tcp", "/proc/net/tcp6")):
    ports = set()
    for table in tables:
        for row in (_read(table) or "").splitlines()[1:]:
            parts = row.split()
            address, port = parts[1].rsplit(":", 1)
            if parts[3] == "0A" and set(address) == {"0"}:  # LISTEN on every interface
                ports.add(int(port, 16))
    return sorted(ports)


def run_checks():
    findings, skipped = [], []

    def add(severity, title, evidence, fix):
        findings.append({"severity": severity, "title": title, "evidence": evidence, "fix": fix})

    if os.name != "posix":
        return {"findings": [], "skipped": ["host checks currently support Linux only"]}

    ufw = _read("/etc/ufw/ufw.conf")
    if ufw is None:
        skipped.append("firewall: ufw not installed")
    elif "ENABLED=yes" not in ufw:
        add("medium", "Firewall is disabled", "/etc/ufw/ufw.conf has no ENABLED=yes", "sudo ufw enable")

    ports = exposed_ports()
    if ports:
        add("info", "Services listening on all interfaces", "TCP ports " + ", ".join(map(str, ports)),
            "Stop what you do not need, or bind it to 127.0.0.1")

    admins = [r.split(":")[0] for r in (_read("/etc/passwd") or "").splitlines() if r.split(":")[2:3] == ["0"]]
    if [a for a in admins if a != "root"]:
        add("high", "Extra accounts with UID 0", ", ".join(admins), "Give every non-root account its own UID")

    ssh = _read("/etc/ssh/sshd_config")
    for row in (ssh or "").splitlines():
        words = row.lower().split()
        if words[:2] == ["permitrootlogin", "yes"]:
            add("high", "SSH allows root login", row.strip(), "PermitRootLogin no")

    writable = []
    for folder, _, names in os.walk("/etc"):
        for name in names:
            path = os.path.join(folder, name)
            try:
                mode = os.lstat(path).st_mode
            except OSError:
                continue
            if stat.S_ISREG(mode) and mode & stat.S_IWOTH:
                writable.append(path)
    if writable:
        add("high", "World-writable files in /etc", ", ".join(writable[:10]), "chmod o-w <file>")

    sudo = _output(["sudo", "-n", "-l"], 10)
    if sudo and "NOPASSWD" in sudo:
        add("high", "Passwordless sudo for this user", "sudo -l lists NOPASSWD (normal in a live session)",
            "Install to disk, or remove the NOPASSWD rule")

    upgrades = _output(["apt", "list", "--upgradable"])
    if upgrades is None:
        skipped.append("updates: apt not available")
    else:
        pending = [r.split("/")[0] for r in upgrades.splitlines() if "/" in r]
        if pending:
            add("medium", f"{len(pending)} package updates pending", ", ".join(pending[:10]),
                "sudo apt update && sudo apt upgrade")

    failed = _output(["systemctl", "--failed", "--no-legend", "--plain"])
    if failed is None:
        skipped.append("services: systemctl not available")
    elif failed.strip():
        add("medium", "Failed system services", failed.strip()[:400], "journalctl -u <service>")
    return {"findings": findings, "skipped": skipped}
