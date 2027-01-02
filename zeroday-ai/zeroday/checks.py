"""Deterministic, read-only host checks. They need no AI model."""
import json
import os
import re
import shutil
import stat
import subprocess
import sys
from pathlib import Path


def _output(argv, timeout=60):
    if not shutil.which(argv[0]):
        return None
    try:
        return subprocess.run(argv, capture_output=True, text=True, errors="replace", timeout=timeout,
                              check=True, env={**os.environ, "LC_ALL": "C"}).stdout
    except (OSError, subprocess.SubprocessError):
        return None


def _read(path):
    try:
        return Path(path).read_text(errors="replace")
    except OSError:
        return None


def exposed_ports(tables=("/proc/net/tcp", "/proc/net/tcp6"), *, skipped=None):
    ports = set()
    for table in tables:
        rows = (_read(table) or "").splitlines()
        if not rows or "local_address" not in rows[0].split():
            if skipped is not None:
                skipped.append(f"TCP: {table} unavailable or invalid")
            continue
        incomplete = False
        for row in rows[1:]:
            parts = row.split()
            if (len(parts) < 4 or not re.fullmatch(r"(?:[0-9a-f]{8}|[0-9a-f]{32}):[0-9a-f]{4}", parts[1], re.I)
                    or not re.fullmatch(r"[0-9a-f]{2}", parts[3], re.I)):
                incomplete = True
                continue
            address, port = parts[1].rsplit(":", 1)
            if parts[3].upper() == "0A" and set(address) == {"0"}:  # LISTEN on every interface
                ports.add(int(port, 16))
        if incomplete and skipped is not None:
            skipped.append(f"TCP: some rows in {table} could not be read")
    return sorted(ports)


def _check_permissions(add, skipped):
    writable = []
    incomplete = False

    def unreadable(_error):
        nonlocal incomplete
        incomplete = True

    for folder, _, names in os.walk("/etc", onerror=unreadable):
        for name in names:
            path = os.path.join(folder, name)
            try:
                mode = os.lstat(path).st_mode
            except OSError:
                incomplete = True
                continue
            if stat.S_ISREG(mode) and mode & stat.S_IWOTH:
                writable.append(path)
    if incomplete:
        skipped.append("permissions: some files or directories under /etc were inaccessible")
    if writable:
        add("high", "World-writable files in /etc", ", ".join(writable[:10]),
            "Review ownership and remove unnecessary write access for others")


def run_checks():
    findings, skipped = [], []

    def add(severity, title, evidence, fix):
        findings.append({"severity": severity, "title": title, "evidence": evidence, "fix": fix})

    if sys.platform != "linux":
        return {"findings": [], "skipped": ["host checks currently support Linux only"]}

    apparmor = (_read("/sys/module/apparmor/parameters/enabled") or "").strip()
    if apparmor == "N":
        add("medium", "AppArmor is disabled", "The kernel reports AppArmor disabled",
            "Review AppArmor and kernel boot settings before enabling it")
    elif apparmor != "Y":
        skipped.append("AppArmor: kernel status unavailable")

    ufw = _read("/etc/ufw/ufw.conf")
    # This file describes boot preferences, not the live packet filter.
    flags = [m[1] for line in (ufw or "").splitlines()
             if (m := re.fullmatch(r"\s*ENABLED\s*=\s*([^#\s]+)\s*(?:#.*)?", line))]
    if flags == ["no"]:
        add("medium", "UFW is disabled at boot", "/etc/ufw/ufw.conf sets ENABLED=no",
            "Review the active firewall and required connections before changing UFW")
    elif flags != ["yes"]:
        skipped.append("firewall: UFW boot setting unavailable or ambiguous")

    ports = exposed_ports(skipped=skipped)
    if ports:
        add("info", "Services listening on all interfaces", "TCP ports " + ", ".join(map(str, ports)),
            "Stop what you do not need, or bind it to 127.0.0.1")

    accounts = [row.split(":") for row in (_read("/etc/passwd") or "").splitlines() if row.strip()]
    valid = [r for r in accounts if len(r) == 7 and r[0] and r[2].isdecimal()]
    admins = [r[0] for r in valid if re.fullmatch("0+", r[2]) and r[0] != "root"]
    if not valid or len(valid) != len(accounts):
        skipped.append("accounts: /etc/passwd unavailable or incomplete")
    if admins:
        add("high", "Extra accounts with UID 0", ", ".join(admins), "Give every non-root account its own UID")

    ssh = _read("/etc/ssh/sshd_config")
    if ssh is None:
        skipped.append("SSH: /etc/ssh/sshd_config unavailable")
    partial, seen_root_login = False, False
    for row in (ssh or "").splitlines():
        words = row.partition("#")[0].lower().replace("=", " ").split()
        if words[:1] == ["include"]:
            partial = True
        if words[:1] == ["match"]:
            partial = True
            break
        if not seen_root_login and words[:2] == ["permitrootlogin", "yes"]:
            add("high", "SSH configuration contains PermitRootLogin yes", "Global setting in /etc/ssh/sshd_config",
                "Check the effective SSH configuration and restrict root login")
        if words[:1] == ["permitrootlogin"]:
            seen_root_login = True
    if partial:
        skipped.append("SSH: included files and conditional settings were not evaluated")

    _check_permissions(add, skipped)

    sudo = _output(["sudo", "-n", "-l"], 10)
    if sudo is None:
        skipped.append("sudo: policy could not be queried without prompting")
    elif "NOPASSWD" in sudo:
        add("high", "Passwordless sudo for this user", "sudo -l lists NOPASSWD (normal in a live session)",
            "Install to disk, or remove the NOPASSWD rule")

    upgrades = _output(["apt", "list", "--upgradable"])
    if upgrades is None:
        skipped.append("updates: apt query unavailable")
    else:
        pending = [r.split("/")[0] for r in upgrades.splitlines() if "/" in r]
        if pending:
            add("medium", f"{len(pending)} package updates pending", ", ".join(pending[:10]),
                "sudo apt update && sudo apt upgrade")

    failed = _output(["systemctl", "--failed", "--no-legend", "--plain"])
    if failed is None:
        skipped.append("services: systemctl query unavailable")
    elif failed.strip():
        add("medium", "Failed system services", failed.strip()[:400], "journalctl -u <service>")
    return {"findings": findings, "skipped": skipped}


def format_report(report):
    """Keep the CLI and desktop summaries consistent, including partial results."""
    findings, skipped = report["findings"], report["skipped"]
    ranks = {"high": 0, "medium": 1, "low": 2, "info": 3}
    lines = [f"Security check{' (incomplete)' if skipped else ''} · {len(findings)} findings"]
    if skipped:
        lines.append("Some checks could not finish. An empty list of findings does not mean the system is safe.")
        lines.extend(f"  Not checked: {item}" for item in skipped)
    for item in sorted(findings, key=lambda f: ranks.get(f["severity"], 4)):
        lines.extend(["", f"[{item['severity']}] {item['title']}",
                      f"  Evidence: {item['evidence']}", f"  Next step: {item['fix']}"])
    return "\n".join(lines)


def model_report(limit):
    """Bound the model input without cutting a JSON record mid-field."""
    report = run_checks()
    text = json.dumps(report, ensure_ascii=False)
    if len(text) <= limit:
        return text
    # Titles, severities and skipped reasons are bounded by the fixed set of checks.
    summary = [{"severity": f["severity"], "title": f["title"]} for f in report["findings"]]
    compact = json.dumps({"findings": summary, "skipped": report["skipped"],
                          "note": "Details omitted. Use zeroday check for full evidence."}, ensure_ascii=False)
    if len(compact) > limit:
        return json.dumps({"findings": [], "skipped": ["Report too large. Use zeroday check for full evidence."]})
    return compact
