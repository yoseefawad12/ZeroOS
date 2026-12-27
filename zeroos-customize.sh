#!/bin/bash
# Runs from zeroos-build after lb config and before lb build.
set -euo pipefail
R="config/includes.chroot"
mkdir -p config/package-lists config/hooks/normal "$R/usr/share/zeroos" \
 "$R/usr/share/desktop-directories" "$R/etc/xdg/menus/applications-merged" \
 "$R/usr/local/bin" "$R/etc/skel/.config/autostart"

cat > "$R/usr/share/zeroos/tools.list" <<'TOOLS'
Recon|nmap|nmap|cli|Network and port discovery
Recon|masscan|masscan|cli|High-speed port scanner
Recon|arp-scan|arp-scan|cli|Local network discovery
Recon|dnsutils|dig|cli|DNS diagnostics
Recon|whois|whois|cli|Domain registration lookup
Recon|traceroute|traceroute|cli|Network route tracing
Recon|netcat-openbsd|nc|cli|TCP and UDP utility
Recon|socat|socat|cli|Advanced socket relay
Web|sqlmap|sqlmap|cli|SQL injection testing
Web|nikto|nikto|cli|Web server assessment
Web|gobuster|gobuster|cli|Content and directory discovery
Web|ffuf|ffuf|cli|Web fuzzing
Web|dirb|dirb|cli|Web content scanner
Web|whatweb|whatweb|cli|Web technology fingerprinting
Web|wapiti|wapiti|cli|Web vulnerability scanner
Web|mitmproxy|mitmproxy|cli|HTTP traffic inspection proxy
Wireless|aircrack-ng|aircrack-ng|cli|Wireless security auditing
Wireless|wifite|wifite|cli|Wireless audit automation
Wireless|reaver|reaver|cli|WPS security auditing
Wireless|kismet|kismet|cli|Wireless network discovery
Wireless|bettercap|bettercap|cli|Network protocol analysis
Wireless|hping3|hping3|cli|Packet crafting and testing
Wireless|python3-scapy|scapy|cli|Interactive packet manipulation
Passwords|hydra|hydra|cli|Online authentication auditing
Passwords|john|john|cli|Password hash auditing
Passwords|hashcat|hashcat|cli|GPU password recovery
Passwords|crunch|crunch|cli|Wordlist generation
Passwords|cewl|cewl|cli|Targeted wordlist generation
Network|wireshark|wireshark|gui|Graphical packet analysis
Network|tshark|tshark|cli|Command-line packet analysis
Network|tcpdump|tcpdump|cli|Packet capture
Network|proxychains4|proxychains4|cli|Proxy chaining
Network|tor|tor|cli|Tor network service
Network|openvpn|openvpn|cli|VPN client
Network|wireguard-tools|wg|cli|WireGuard networking
Blue Team|suricata|suricata|cli|Network intrusion detection
Blue Team|snort|snort|cli|Network intrusion detection
Blue Team|fail2ban|fail2ban-client|cli|Brute-force defense
Blue Team|lynis|lynis|cli|Linux security auditing
Blue Team|rkhunter|rkhunter|cli|Rootkit checks
Blue Team|chkrootkit|chkrootkit|cli|Rootkit checks
Blue Team|clamav|clamscan|cli|Malware scanning
Blue Team|aide|aide|cli|File integrity monitoring
Blue Team|yara|yara|cli|Malware pattern matching
Blue Team|auditd|auditctl|cli|System audit events
Forensics|sleuthkit|fls|cli|Digital forensic toolkit
Forensics|testdisk|testdisk|cli|Partition recovery
Forensics|foremost|foremost|cli|File carving
Forensics|binwalk|binwalk|cli|Firmware analysis
Forensics|libimage-exiftool-perl|exiftool|cli|Metadata inspection
Reverse Engineering|gdb|gdb|cli|Native debugger
Reverse Engineering|radare2|r2|cli|Reverse engineering framework
Reverse Engineering|strace|strace|cli|System call tracing
Reverse Engineering|ltrace|ltrace|cli|Library call tracing
System|htop|htop|cli|Process monitor
System|btop|btop|cli|Resource monitor
System|gparted|gparted|gui|Partition editor
System|gufw|gufw|gui|Firewall configuration
System|keepassxc|keepassxc|gui|Password manager
Development|git|git|cli|Version control
Development|git-cola|git-cola|gui|Graphical Git client
Development|meld|meld|gui|Visual diff and merge
Development|gh|gh|cli|GitHub CLI
Development|git-lfs|git-lfs|cli|Large file support
Development|curl|curl|cli|HTTP and API requests
Development|wget|wget|cli|File retrieval
Development|jq|jq|cli|JSON processing
Development|python3-venv|python3|cli|Python environments
TOOLS

cat >> config/package-lists/zeroos.list.chroot <<'PKGS'
xfce4-whiskermenu-plugin xfce4-appfinder xfce4-panel xfce4-session
xfce4-terminal xterm dbus-x11 exo-utils git git-lfs git-cola meld gh libsecret-tools
fonts-firacode fonts-jetbrains-mono papirus-icon-theme
network-manager-openvpn network-manager-openvpn-gnome
PKGS

cat > "$R/usr/local/bin/zeroos-open-tool" <<'PY'
#!/usr/bin/python3
import shlex, shutil, subprocess, sys
if len(sys.argv) < 3:
    raise SystemExit("Usage: zeroos-open-tool TITLE COMMAND")
title, command = sys.argv[1], sys.argv[2]
terminal = shutil.which("xfce4-terminal") or shutil.which("xterm")
if not terminal:
    raise SystemExit("No terminal emulator is installed")
if not shutil.which(command):
    script = "echo " + shlex.quote(command + " is not installed") + "; exec bash"
else:
    script = shlex.quote(command) + " --help 2>&1; echo; echo 'ZeroOS terminal session'; exec bash"
if terminal.endswith("xterm"):
    subprocess.Popen([terminal, "-T", title, "-e", "bash", "-lc", script])
else:
    subprocess.Popen([terminal, "--title=" + title, "--hold", "--command",
                      "bash -lc " + shlex.quote(script)])
PY
chmod 755 "$R/usr/local/bin/zeroos-open-tool"

cat > "$R/etc/xdg/menus/applications-merged/zeroos.menu" <<'XML'
<!DOCTYPE Menu PUBLIC "-//freedesktop//DTD Menu 1.0//EN" "http://www.freedesktop.org/standards/menu-spec/1.0/menu.dtd">
<Menu>
 <Name>Applications</Name>
 <Menu>
  <Name>ZeroOS Security</Name><Directory>zeroos-security.directory</Directory>
  <Menu><Name>Recon</Name><Directory>zeroos-recon.directory</Directory><Include><Category>X-ZeroOS-Recon</Category></Include></Menu>
  <Menu><Name>Web Security</Name><Directory>zeroos-web.directory</Directory><Include><Category>X-ZeroOS-Web</Category></Include></Menu>
  <Menu><Name>Wireless</Name><Directory>zeroos-wireless.directory</Directory><Include><Category>X-ZeroOS-Wireless</Category></Include></Menu>
  <Menu><Name>Password Auditing</Name><Directory>zeroos-passwords.directory</Directory><Include><Category>X-ZeroOS-Passwords</Category></Include></Menu>
  <Menu><Name>Network Analysis</Name><Directory>zeroos-network.directory</Directory><Include><Category>X-ZeroOS-Network</Category></Include></Menu>
  <Menu><Name>Blue Team</Name><Directory>zeroos-blue-team.directory</Directory><Include><Category>X-ZeroOS-BlueTeam</Category></Include></Menu>
  <Menu><Name>Digital Forensics</Name><Directory>zeroos-forensics.directory</Directory><Include><Category>X-ZeroOS-Forensics</Category></Include></Menu>
  <Menu><Name>Reverse Engineering</Name><Directory>zeroos-reverse.directory</Directory><Include><Category>X-ZeroOS-Reverse</Category></Include></Menu>
  <Menu><Name>System</Name><Directory>zeroos-system.directory</Directory><Include><Category>X-ZeroOS-System</Category></Include></Menu>
  <Menu><Name>Development</Name><Directory>zeroos-development.directory</Directory><Include><Category>X-ZeroOS-Development</Category></Include></Menu>
 </Menu>
</Menu>
XML
cat > "$R/usr/share/desktop-directories/zeroos-security.directory" <<'EOF'
[Desktop Entry]
Type=Directory
Name=ZeroOS Security
Icon=security-high
EOF
for item in 'recon|Recon' 'web|Web Security' 'wireless|Wireless' 'passwords|Password Auditing' 'network|Network Analysis' 'blue-team|Blue Team' 'forensics|Digital Forensics' 'reverse|Reverse Engineering' 'system|System' 'development|Development'; do
 IFS='|' read -r id name <<< "$item"
 printf '[Desktop Entry]\nType=Directory\nName=%s\nIcon=security-high\n' "$name" > "$R/usr/share/desktop-directories/zeroos-$id.directory"
done

cat > config/hooks/normal/0950-zeroos-native-menu.hook.chroot <<'HOOK'
#!/bin/bash
set -euo pipefail
mkdir -p /usr/share/applications
while IFS='|' read -r group package command kind description; do
 [[ -n "$group" && -n "$command" ]] || continue
 command -v "$command" >/dev/null 2>&1 || continue
 case "$group" in
  Recon) cat=X-ZeroOS-Recon; icon=network-workgroup ;;
  Web) cat=X-ZeroOS-Web; icon=applications-internet ;;
  Wireless) cat=X-ZeroOS-Wireless; icon=network-wireless ;;
  Passwords) cat=X-ZeroOS-Passwords; icon=dialog-password ;;
  Network) cat=X-ZeroOS-Network; icon=network-wired ;;
  "Blue Team") cat=X-ZeroOS-BlueTeam; icon=security-high ;;
  Forensics) cat=X-ZeroOS-Forensics; icon=drive-harddisk ;;
  "Reverse Engineering") cat=X-ZeroOS-Reverse; icon=applications-development ;;
  Development) cat=X-ZeroOS-Development; icon=applications-development ;;
  *) cat=X-ZeroOS-System; icon=preferences-system ;;
 esac
 safe="$(printf '%s' "$command" | tr -c 'A-Za-z0-9._-' '_')"
 file="/usr/share/applications/zeroos-$safe.desktop"
 if [[ "$kind" == gui ]]; then
  exec_line="$command"; term=false
 else
  exec_line="zeroos-open-tool $command $command"; term=false
 fi
 cat > "$file" <<EOF
[Desktop Entry]
Type=Application
Name=$command — $description
Comment=$description
Exec=$exec_line
Icon=$icon
Terminal=$term
Categories=Security;$cat;
StartupNotify=false
EOF
done < /usr/share/zeroos/tools.list
cat > /usr/share/applications/zeroos-github.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=GitHub
Comment=Open GitHub in the browser
Exec=xdg-open https://github.com
Icon=web-browser
Terminal=false
Categories=Network;Development;X-ZeroOS-Development;
EOF
cat > /usr/share/applications/zeroos-gh-auth.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=GitHub CLI Login
Comment=Sign in to GitHub CLI with your own account
Exec=zeroos-open-tool gh gh
Icon=utilities-terminal
Terminal=false
Categories=Development;X-ZeroOS-Development;
EOF
HOOK
chmod 755 config/hooks/normal/0950-zeroos-native-menu.hook.chroot

cat > "$R/usr/local/bin/zeroos-first-login" <<'FIRST'
#!/bin/bash
set -u
[ -e "$HOME/.config/zeroos-first-login-done" ] && exit 0
mkdir -p "$HOME/.config"
xfconf-query -c xsettings -p /Net/ThemeName --create -t string -s Adwaita-dark 2>/dev/null || true
xfconf-query -c xsettings -p /Net/IconThemeName --create -t string -s Papirus-Dark 2>/dev/null || true
xfconf-query -c xsettings -p /Gtk/FontName --create -t string -s "JetBrains Mono 10" 2>/dev/null || true
xfconf-query -c xfwm4 -p /general/use_compositing --create -t bool -s true 2>/dev/null || true
xfconf-query -c xfwm4 -p /general/show_dock_shadow --create -t bool -s true 2>/dev/null || true
wall=/usr/share/zeroos/wallpaper.svg
if [ -f "$wall" ]; then
 props="$(xfconf-query -c xfce4-desktop -l 2>/dev/null | grep 'last-image$' || true)"
 if [ -n "$props" ]; then
  while IFS= read -r p; do xfconf-query -c xfce4-desktop -p "$p" -s "$wall" 2>/dev/null || true; done <<< "$props"
 else
  xfconf-query -c xfce4-desktop -p /backdrop/screen0/monitor0/workspace0/last-image --create -t string -s "$wall" 2>/dev/null || true
 fi
fi
xfdesktop --reload 2>/dev/null || true
touch "$HOME/.config/zeroos-first-login-done"
FIRST
chmod 755 "$R/usr/local/bin/zeroos-first-login"
cat > "$R/etc/skel/.config/autostart/zeroos-first-login.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=ZeroOS Desktop Setup
Exec=/usr/local/bin/zeroos-first-login
OnlyShowIn=XFCE;
X-GNOME-Autostart-enabled=true
EOF
rm -f "$R/etc/skel/Desktop/offensive.desktop" "$R/etc/skel/Desktop/defensive.desktop"
rm -f "$R/etc/skel/.config/autostart/zeroos.desktop"


# Replace the prototype wallpaper with a higher-contrast cyber workstation identity.
cat > "$R/usr/share/zeroos/wallpaper.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" width="2560" height="1440" viewBox="0 0 2560 1440">
<defs>
 <linearGradient id="bg" x1="0" y1="0" x2="1" y2="1"><stop stop-color="#050914"/><stop offset=".52" stop-color="#0b1424"/><stop offset="1" stop-color="#071b25"/></linearGradient>
 <radialGradient id="aura"><stop stop-color="#00e5c4" stop-opacity=".22"/><stop offset="1" stop-color="#00e5c4" stop-opacity="0"/></radialGradient>
 <linearGradient id="edge" x1="0" y1="0" x2="1" y2="1"><stop stop-color="#26f0d0"/><stop offset="1" stop-color="#7666ff"/></linearGradient>
 <pattern id="grid" width="54" height="54" patternUnits="userSpaceOnUse"><path d="M54 0H0V54" fill="none" stroke="#55d9d0" stroke-opacity=".07" stroke-width="1"/></pattern>
 <filter id="glow"><feGaussianBlur stdDeviation="12" result="b"/><feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
</defs>
<rect width="2560" height="1440" fill="url(#bg)"/><rect width="2560" height="1440" fill="url(#grid)"/>
<circle cx="1900" cy="610" r="720" fill="url(#aura)"/>
<g opacity=".26" fill="none" stroke="#22dfcf" stroke-width="2">
 <path d="M0 250H380L520 390H900M0 310H340L500 470H780M2560 210H2200L2050 360H1800M2560 270H2260L2100 430H1880"/>
 <path d="M120 1440V1180L300 1000H600M2450 1440V1190L2270 1010H2010"/>
 <path d="M1000 0V150L1120 270H1300M1550 0V120L1430 240H1300"/>
</g>
<g fill="#26e6d1" opacity=".65">
 <circle cx="380" cy="250" r="5"/><circle cx="900" cy="390" r="5"/><circle cx="2200" cy="210" r="5"/><circle cx="1800" cy="360" r="5"/><circle cx="300" cy="1000" r="5"/><circle cx="2270" cy="1010" r="5"/>
</g>
<g transform="translate(1840 650)" filter="url(#glow)">
 <path d="M0 -370L300 -260V-40C300 170 165 310 0 390C-165 310 -300 170 -300 -40V-260Z" fill="#081521" fill-opacity=".42" stroke="url(#edge)" stroke-width="7"/>
 <path d="M0 -275L215 -195V-45C215 115 120 225 0 285C-120 225 -215 115 -215 -45V-195Z" fill="none" stroke="#2cebd2" stroke-opacity=".55" stroke-width="2"/>
 <path d="M-105 -10L-25 70L130 -105" fill="none" stroke="#46f4dc" stroke-width="20" stroke-linecap="round" stroke-linejoin="round"/>
 <circle cx="0" cy="-370" r="8" fill="#8e79ff"/><circle cx="300" cy="-40" r="8" fill="#8e79ff"/><circle cx="-300" cy="-40" r="8" fill="#8e79ff"/>
</g>
<g transform="translate(150 850)">
 <text x="0" y="0" font-family="JetBrains Mono,DejaVu Sans Mono,monospace" font-size="150" font-weight="bold" letter-spacing="-5" fill="#e9f6ff">ZERO<tspan fill="#32e8d0">OS</tspan></text>
 <path d="M5 55H710" stroke="url(#edge)" stroke-width="5"/>
 <text x="8" y="120" font-family="JetBrains Mono,DejaVu Sans Mono,monospace" font-size="30" letter-spacing="9" fill="#a6bdd0">CYBERSECURITY WORKSTATION</text>
 <text x="8" y="185" font-family="JetBrains Mono,DejaVu Sans Mono,monospace" font-size="19" letter-spacing="4" fill="#607f96">RECON  /  DEFENSE  /  FORENSICS  /  RESEARCH</text>
</g>
<g opacity=".45" font-family="JetBrains Mono,monospace" font-size="17" fill="#47d8cb">
 <text x="150" y="180">[ ZEROOS SYSTEM INTERFACE ]</text><text x="150" y="215">STATUS: ONLINE</text>
 <text x="2200" y="180">SECURE ENVIRONMENT</text><text x="2200" y="215">KERNEL / LINUX</text>
</g>
</svg>
SVG

mkdir -p "$R/etc/skel/.config/xfce4/terminal"
cat > "$R/etc/skel/.config/xfce4/terminal/terminalrc" <<'TERM'
[Configuration]
FontName=JetBrains Mono 11
MiscAlwaysShowTabs=TRUE
MiscBell=FALSE
MiscConfirmClose=TRUE
MiscDefaultGeometry=112x32
MiscMenubarDefault=FALSE
MiscMouseAutohide=TRUE
MiscToolbarDefault=FALSE
ScrollingLines=10000
ColorForeground=#dce8f5
ColorBackground=#070d18
ColorCursor=#32e8d0
ColorPalette=#101827;#ff5c70;#35e0b1;#f5c76b;#5da9ff;#a78bfa;#35d6e8;#dce8f5;#53657a;#ff7188;#55f0c0;#ffdc88;#82bdff;#c4a8ff;#75efff;#ffffff
TERM

mkdir -p "$R/etc/lightdm"
cat > "$R/etc/lightdm/lightdm-gtk-greeter.conf" <<'GREETER'
[greeter]
background=/usr/share/zeroos/wallpaper.svg
theme-name=Adwaita-dark
icon-theme-name=Papirus-Dark
font-name=JetBrains Mono 10
xft-antialias=true
GREETER

# GitHub CLI needs the user's own interactive login; never bake credentials into the ISO.
cat >> config/hooks/normal/0950-zeroos-native-menu.hook.chroot <<'HOOK2'
cat > /usr/local/bin/zeroos-gh-login <<'EOF'
#!/bin/sh
if command -v xfce4-terminal >/dev/null 2>&1; then
  exec xfce4-terminal --title="GitHub CLI Login" --hold --command="bash -lc 'gh auth login && gh auth setup-git; exec bash'"
fi
exec xterm -T "GitHub CLI Login" -e bash -lc 'gh auth login; exec bash'
EOF
chmod 755 /usr/local/bin/zeroos-gh-login
sed -i 's|Exec=zeroos-open-tool gh gh|Exec=zeroos-gh-login|' /usr/share/applications/zeroos-gh-auth.desktop
HOOK2


# Persistent desktop navigation: this is started by XFCE as a dock, not opened
# as a separate launcher window. Each section opens a cascading tool menu.
cat > "$R/usr/local/bin/zeroos-sidebar" <<'PY'
#!/usr/bin/python3
import os, shutil, subprocess, gi
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk, Gdk

TOOLS = []
try:
    with open("/usr/share/zeroos/tools.list", encoding="utf-8") as handle:
        for line in handle:
            parts = line.strip().split("|", 4)
            if len(parts) == 5:
                TOOLS.append(parts)
except OSError:
    pass

CSS = b"""
window.zeroos-sidebar {
  background-color: rgba(5, 12, 25, 0.94);
  border: 1px solid rgba(44, 235, 210, 0.42);
  border-radius: 18px;
}
label.brand {
  color: #e9fbff; font-family: 'JetBrains Mono'; font-size: 19px;
  font-weight: 900; letter-spacing: 2px;
}
label.tagline { color: #42e8d5; font-family: 'JetBrains Mono'; font-size: 8px; }
label.status { color: #42e8d5; font-family: 'JetBrains Mono'; font-size: 9px; }
button.nav {
  background-image: none; background-color: rgba(16, 31, 49, 0.72);
  color: #dceaf6; border: 1px solid rgba(70, 111, 139, 0.32);
  border-radius: 11px; padding: 9px 3px; box-shadow: none;
}
button.nav:hover, button.nav:focus {
  background-image: none; background-color: rgba(20, 82, 91, 0.88);
  border: 1px solid #42e8d5; color: #ffffff;
}
button.nav label { color: #dceaf6; font-family: 'JetBrains Mono'; font-size: 9px; }
menu, menuitem {
  background-color: #0b1728; color: #e6f2ff;
  border: 1px solid rgba(66, 232, 213, 0.45);
}
menuitem:hover { background-color: #174e59; color: #ffffff; }
separator { background-color: rgba(66, 232, 213, 0.35); }
"""
provider = Gtk.CssProvider()
provider.load_from_data(CSS)
Gtk.StyleContext.add_provider_for_screen(
    Gdk.Screen.get_default(), provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
)

def launch_tool(command, kind):
    if kind == "gui":
        if shutil.which(command):
            subprocess.Popen([command])
    else:
        subprocess.Popen(["zeroos-open-tool", command, command])

def add_item(menu, label, callback, icon=None):
    item = Gtk.MenuItem(label=label)
    if icon:
        image = Gtk.Image.new_from_icon_name(icon, Gtk.IconSize.MENU)
        item.set_image(image)
        item.set_always_show_image(True)
    item.connect("activate", callback)
    menu.append(item)
    return item

def add_group(menu, group):
    sub = Gtk.Menu()
    for section, package, command, kind, description in TOOLS:
        if section == group and shutil.which(command):
            add_item(sub, command + "  —  " + description,
                     lambda _item, c=command, k=kind: launch_tool(c, k),
                     "utilities-terminal" if kind == "cli" else "application-x-executable")
    if len(sub.get_children()) == 0:
        add_item(sub, "No installed tools in this category",
                 lambda _item: None, "dialog-information")
    parent = Gtk.MenuItem(label=group)
    parent.set_submenu(sub)
    menu.append(parent)

def make_menu(section):
    menu = Gtk.Menu()
    if section == "offensive":
        for group in ["Recon", "Web", "Wireless", "Passwords"]:
            add_group(menu, group)
    elif section == "defensive":
        for group in ["Blue Team", "Network", "System"]:
            add_group(menu, group)
    elif section == "forensics":
        for group in ["Forensics", "Reverse Engineering"]:
            add_group(menu, group)
    elif section == "osint":
        for command in ["whois", "dig", "whatweb", "exiftool", "nmap"]:
            match = next((t for t in TOOLS if t[2] == command and shutil.which(command)), None)
            if match:
                add_item(menu, command + "  —  " + match[4],
                         lambda _item, c=command: launch_tool(c, "cli"), "network-workgroup")
    elif section == "github":
        add_item(menu, "Open GitHub website",
                 lambda _item: subprocess.Popen(["xdg-open", "https://github.com"]),
                 "web-browser")
        add_item(menu, "Sign in and configure Git",
                 lambda _item: subprocess.Popen(["zeroos-gh-login"]), "utilities-terminal")
        if shutil.which("git-cola"):
            add_item(menu, "Git Cola",
                     lambda _item: subprocess.Popen(["git-cola"]), "applications-development")
    elif section == "dashboard":
        add_item(menu, "System Task Manager",
                 lambda _item: subprocess.Popen(["xfce4-taskmanager"]), "utilities-system-monitor")
        add_item(menu, "Live Resource Monitor",
                 lambda _item: subprocess.Popen(["zeroos-open-tool", "btop", "btop"])
                 if shutil.which("btop") else None, "utilities-system-monitor")
    elif section == "terminal":
        terminal = shutil.which("xfce4-terminal") or shutil.which("xterm")
        if terminal:
            add_item(menu, "Open Terminal",
                     lambda _item, t=terminal: subprocess.Popen([t]), "utilities-terminal")
    elif section == "files":
        add_item(menu, "Open File Manager",
                 lambda _item: subprocess.Popen(["thunar"]), "system-file-manager")
    elif section == "settings":
        add_item(menu, "System Settings",
                 lambda _item: subprocess.Popen(["xfce4-settings-manager"]), "preferences-system")
    menu.show_all()
    return menu

class Sidebar(Gtk.Window):
    def __init__(self):
        Gtk.Window.__init__(self, title="ZERO OS")
        self.set_name("zeroos-sidebar")
        self.set_type_hint(Gdk.WindowTypeHint.DOCK)
        self.set_decorated(False)
        self.set_resizable(False)
        self.set_keep_above(True)
        self.set_skip_taskbar_hint(True)
        self.set_skip_pager_hint(True)
        self.set_stick(True)
        self.set_opacity(0.96)
        self.set_default_size(112, 790)
        self.move(14, 92)
        self.get_style_context().add_class("zeroos-sidebar")

        root = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        root.set_border_width(9)
        self.add(root)

        brand = Gtk.Label()
        brand.set_markup("<span foreground='#42e8d5'>ZERO</span><span foreground='#f1f8ff'>OS</span>")
        brand.get_style_context().add_class("brand")
        root.pack_start(brand, False, False, 4)
        tagline = Gtk.Label(label="CYBER SYSTEM")
        tagline.get_style_context().add_class("tagline")
        root.pack_start(tagline, False, False, 0)
        root.pack_start(Gtk.Separator(), False, False, 5)

        buttons = [
            ("⌂", "Dashboard", "dashboard"),
            ("⌁", "Offensive", "offensive"),
            ("◈", "Defensive", "defensive"),
            ("▤", "Digital Forensics", "forensics"),
            ("◎", "OSINT", "osint"),
            ("⌘", "GitHub", "github"),
            ("$_", "Terminal", "terminal"),
            ("▣", "Files", "files"),
            ("⚙", "Settings", "settings"),
        ]
        for glyph, label, key in buttons:
            button = Gtk.Button()
            button.get_style_context().add_class("nav")
            stack = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=3)
            symbol = Gtk.Label(label=glyph)
            symbol.set_markup("<span foreground='#42e8d5' size='x-large'>" + glyph + "</span>")
            caption = Gtk.Label(label=label)
            caption.set_line_wrap(True)
            caption.set_max_width_chars(11)
            stack.pack_start(symbol, False, False, 0)
            stack.pack_start(caption, False, False, 0)
            button.add(stack)
            button.connect("clicked", self.open_menu, key)
            root.pack_start(button, False, False, 0)

        root.pack_end(Gtk.Separator(), False, False, 4)
        status = Gtk.Label(label="● ONLINE")
        status.get_style_context().add_class("status")
        root.pack_end(status, False, False, 5)
        footer = Gtk.Label(label="ZERO / SEC")
        footer.get_style_context().add_class("tagline")
        root.pack_end(footer, False, False, 0)

    def open_menu(self, button, key):
        menu = make_menu(key)
        menu.popup(None, None, None, None, 0, Gtk.get_current_event_time())

window = Sidebar()
window.connect("destroy", Gtk.main_quit)
window.show_all()
Gtk.main()
PY
chmod 755 "$R/usr/local/bin/zeroos-sidebar"

cat > "$R/etc/skel/.config/autostart/zeroos-sidebar.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=ZERO OS Desktop Sidebar
Comment=Persistent ZeroOS system navigation
Exec=/usr/local/bin/zeroos-sidebar
OnlyShowIn=XFCE;
X-GNOME-Autostart-enabled=true
EOF

cat >> config/hooks/normal/0950-zeroos-native-menu.hook.chroot <<'HOOK3'
python3 -m py_compile /usr/local/bin/zeroos-sidebar /usr/local/bin/zeroos-open-tool
HOOK3
