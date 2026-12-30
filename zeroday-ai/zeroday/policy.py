"""Decides whether a tool call may run. The model cannot change this decision."""
import ipaddress


def in_scope(target, scope):
    try:
        wanted = ipaddress.ip_network(target, strict=False)
    except ValueError:
        return False
    for entry in scope:
        allowed = ipaddress.ip_network(entry, strict=False)
        if wanted.version == allowed.version and wanted.subnet_of(allowed):
            return True
    return False


def decide(tool, args, scope, approve):
    """Return (allowed, reason). approve(tool, argv) is asked for changes; no approver means no."""
    if tool.risk == "read":
        return True, "read-only"
    if tool.risk == "scan":
        if in_scope(args.get("target", ""), scope):
            return True, "target is in scope"
        return False, "target is outside the authorised scope"
    if tool.risk == "change":
        if approve and approve(tool, tool.argv(args)):
            return True, "approved by the user"
        return False, "the user did not approve this change"
    return False, "unknown risk level"
