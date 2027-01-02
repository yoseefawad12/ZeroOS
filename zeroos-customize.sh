#!/bin/bash
# Runs from zeroos-build after lb config and before lb build.
set -euo pipefail
R="config/includes.chroot"
mkdir -p config/package-lists config/hooks/normal "$R/usr/share/zeroos" \
 "$R/usr/share/desktop-directories" "$R/etc/xdg/menus/applications-merged" \
 "$R/usr/local/bin" "$R/etc/skel/.config/autostart" "$R/etc/xdg/autostart" \
 "$R/usr/share/icons/hicolor/scalable/apps" "$R/usr/share/pixmaps" \
 "$R/usr/local/lib"

# ZeroDay identity mark: shield containing a terminal prompt, never Kali artwork.
cat > "$R/usr/share/zeroos/zeroday-logo.svg" <<'LOGO'
<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256">
 <defs>
  <linearGradient id="crest" x1="0" y1="0" x2="1" y2="1"><stop stop-color="#50fff0"/><stop offset="1" stop-color="#168bd8"/></linearGradient>
  <filter id="glow"><feGaussianBlur stdDeviation="7" result="blur"/><feMerge><feMergeNode in="blur"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
 </defs>
 <g filter="url(#glow)">
  <path d="M128 9L226 47V116C226 184 184 226 128 248C72 226 30 184 30 116V47Z" fill="#061321" fill-opacity=".82" stroke="url(#crest)" stroke-width="9" stroke-linejoin="round"/>
  <path d="M128 31L205 61V116C205 169 173 204 128 225C83 204 51 169 51 116V61Z" fill="none" stroke="#39e8dc" stroke-opacity=".58" stroke-width="3"/>
  <path d="M86 103L116 132L86 161" fill="none" stroke="#70fff2" stroke-width="13" stroke-linecap="round" stroke-linejoin="round"/>
  <path d="M133 163H171" fill="none" stroke="#70fff2" stroke-width="13" stroke-linecap="round"/>
 </g>
</svg>
LOGO
cp "$R/usr/share/zeroos/zeroday-logo.svg" "$R/usr/share/icons/hicolor/scalable/apps/zeroday.svg"
cp "$R/usr/share/zeroos/zeroday-logo.svg" "$R/usr/share/pixmaps/zeroday.svg"

cat > "$R/usr/local/lib/zeroos_layout.py" <<'PY'
"""Resolution-aware geometry shared by the ZeroDay desktop shell."""
def compute_layout(screen_width, screen_height):
    width = max(320, int(screen_width))
    height = max(240, int(screen_height))
    sidebar_width = max(156, min(236, int(width * 0.18)))
    top = max(24, int(height * 0.045))
    bottom = max(56, int(height * 0.075))
    available_height = max(1, height - top - bottom)
    sidebar_height = min(available_height, max(180, int(height * 0.88)))
    left = max(8, int(width * 0.012))
    return {"x": left, "y": top, "width": sidebar_width, "height": sidebar_height}
PY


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
xfce4-terminal xterm dbus-x11 exo-utils python3-gi gir1.2-gtk-3.0 git git-lfs git-cola meld gh libsecret-tools
fonts-firacode fonts-jetbrains-mono papirus-icon-theme
network-manager-openvpn network-manager-openvpn-gnome
python3-gi-cairo gir1.2-wnck-3.0 x11-utils xfce4-pulseaudio-plugin gnupg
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

if [[ ${ZEROOS_PROFILE:-standard} == guardian ]]; then
  # Apply the profile to the generated tree only. Require a clean build directory.
  list="$R/usr/share/zeroos/tools.list"
  awk -F'|' '$1 ~ /^(Blue Team|System|Forensics|Development)$/ && $2 != "snort"' "$list" > "$list.tmp"
  test -s "$list.tmp"
  mv "$list.tmp" "$list"
  printf 'guardian\n' > "$R/usr/share/zeroos/profile"
  printf 'mate-polkit\nmousepad\n' >> config/package-lists/zeroos.list.chroot
  test ! -e config/hooks/normal/0920-zeroos-extras.hook.chroot
else
cat > config/hooks/normal/0920-zeroos-extras.hook.chroot <<'EXTRA'
#!/bin/bash
set -o pipefail
export DEBIAN_FRONTEND=noninteractive
miss=/usr/share/zeroos/missing.txt
for p in amass subfinder theharvester recon-ng cherrytree flameshot mousepad fastfetch; do
  apt-get install -y "$p" </dev/null || echo "$p" >> $miss
done
install -d /usr/share/keyrings
add_repo() { # name key-url repo package
  if curl -fsSL "$2" | gpg --dearmor > /usr/share/keyrings/$1.gpg &&
     echo "deb [signed-by=/usr/share/keyrings/$1.gpg] $3" > /etc/apt/sources.list.d/$1.list &&
     apt-get update && apt-get install -y "$4" </dev/null; then return; fi
  echo "$4" >> $miss; rm -f /etc/apt/sources.list.d/$1.list; apt-get update
}
add_repo metasploit https://apt.metasploit.com/metasploit-framework.gpg.key "https://apt.metasploit.com/ lucid main" metasploit-framework
add_repo vscodium https://gitlab.com/paulcarroty/vscodium-deb-rpm-repo/raw/master/pub.gpg "https://download.vscodium.com/debs vscodium main" codium
if git clone --depth 1 https://github.com/trustedsec/social-engineer-toolkit /opt/setoolkit &&
   apt-get install -y python3-pexpect python3-pycryptodome python3-openssl python3-requests python3-pil </dev/null; then
  printf '#!/bin/sh\ncd /opt/setoolkit && exec sudo python3 setoolkit "$@"\n' > /usr/local/bin/setoolkit
  chmod 755 /usr/local/bin/setoolkit
else echo setoolkit >> $miss; fi
apt-get install -y unzip pipx git </dev/null
get_bin() { # url binary   (pinned releases, no API rate limit)
  rm -rf /tmp/x; mkdir -p /tmp/x
  if curl -fsSL --retry 3 "$1" -o /tmp/x/pkg && { unzip -oq /tmp/x/pkg -d /tmp/x || tar xzf /tmp/x/pkg -C /tmp/x; }; then
    f=$(find /tmp/x -type f -name "$2" | head -1)
    [ -n "$f" ] && install -m755 "$f" "/usr/local/bin/$2" && sed -i "/^$2\$/d" $miss
  fi
  rm -rf /tmp/x
}
get_bin https://github.com/projectdiscovery/subfinder/releases/download/v2.17.0/subfinder_2.17.0_linux_amd64.zip subfinder
get_bin https://github.com/owasp-amass/amass/releases/download/v5.1.3/amass_linux_amd64.tar.gz amass
PIPX_HOME=/opt/pipx PIPX_BIN_DIR=/usr/local/bin pipx install git+https://github.com/laramies/theHarvester.git@4.11.1 && sed -i '/^theharvester$/d' $miss
# dialog that asks for the password when Tool Manager needs root
apt-get install -y xfce-polkit </dev/null || apt-get install -y mate-polkit </dev/null || echo polkit-agent >> $miss
echo "alias neofetch=fastfetch" >> /etc/bash.bashrc
exit 0
EXTRA
chmod 755 config/hooks/normal/0920-zeroos-extras.hook.chroot
fi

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
# ZeroDay desktop replaces XFCE default panel and desktop shortcut clutter.
xfconf-query -c xfce4-desktop -p /desktop-icons/style --create -t int -s 0 2>/dev/null || true
xfconf-query -c xsettings -p /Net/ThemeName --create -t string -s ZeroDay-Dark 2>/dev/null || true
xfconf-query -c xsettings -p /Net/IconThemeName --create -t string -s Papirus-Dark 2>/dev/null || true
xfconf-query -c xsettings -p /Gtk/FontName --create -t string -s "JetBrains Mono 10" 2>/dev/null || true
xfconf-query -c xfwm4 -p /general/use_compositing --create -t bool -s true 2>/dev/null || true
xfconf-query -c xfwm4 -p /general/show_dock_shadow --create -t bool -s true 2>/dev/null || true
for m in $(xrandr --query | awk '/ connected/{print $1}'); do
 for w in 0 1 2 3; do
  p="/backdrop/screen0/monitor$m/workspace$w"
  xfconf-query -c xfce4-desktop -p "$p/last-image" -n -t string -s /usr/share/zeroos/wallpaper.png
  xfconf-query -c xfce4-desktop -p "$p/image-style" -n -t int -s 5
 done
done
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
install -m 644 "$R/etc/skel/.config/autostart/zeroos-first-login.desktop" "$R/etc/xdg/autostart/zeroos-first-login.desktop"
rm -f "$R/etc/skel/Desktop/offensive.desktop" "$R/etc/skel/Desktop/defensive.desktop"
rm -f "$R/etc/skel/.config/autostart/zeroos.desktop"


# ZeroDay cyber identity wallpaper: central terminal shield, no Kali emblem.
cat > "$R/usr/share/zeroos/wallpaper.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" width="2560" height="1440" viewBox="0 0 2560 1440">
<defs>
 <linearGradient id="bg" x1="0" y1="0" x2="1" y2="1"><stop stop-color="#030711"/><stop offset=".52" stop-color="#081321"/><stop offset="1" stop-color="#061d27"/></linearGradient>
 <radialGradient id="aura"><stop stop-color="#00e6d0" stop-opacity=".30"/><stop offset="1" stop-color="#00e6d0" stop-opacity="0"/></radialGradient>
 <linearGradient id="edge" x1="0" y1="0" x2="1" y2="1"><stop stop-color="#6bfff0"/><stop offset=".55" stop-color="#19cfe0"/><stop offset="1" stop-color="#796cff"/></linearGradient>
 <pattern id="grid" width="52" height="52" patternUnits="userSpaceOnUse"><path d="M52 0H0V52" fill="none" stroke="#55d9d0" stroke-opacity=".075" stroke-width="1"/></pattern>
 <filter id="glow"><feGaussianBlur stdDeviation="16" result="blur"/><feMerge><feMergeNode in="blur"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
</defs>
<rect width="2560" height="1440" fill="url(#bg)"/>
<rect width="2560" height="1440" fill="url(#grid)"/>
<circle cx="1280" cy="570" r="650" fill="url(#aura)"/>
<g fill="none" stroke="#22dfcf" stroke-opacity=".25" stroke-width="2">
 <path d="M0 250H380L520 390H820M0 310H340L500 470H760M2560 210H2200L2050 360H1780M2560 270H2260L2100 430H1860"/>
 <path d="M120 1440V1180L300 1000H680M2450 1440V1190L2270 1010H1900M980 0V150L1120 270H1280M1570 0V120L1430 240H1280"/>
</g>
<g fill="#26e6d1" opacity=".7">
 <circle cx="380" cy="250" r="5"/><circle cx="820" cy="390" r="5"/><circle cx="2200" cy="210" r="5"/><circle cx="1780" cy="360" r="5"/><circle cx="300" cy="1000" r="5"/><circle cx="2270" cy="1010" r="5"/>
</g>
<g transform="translate(1280 475) scale(1.12)" filter="url(#glow)">
 <path d="M0 -315L250 -220V-40C250 135 140 250 0 320C-140 250 -250 135 -250 -40V-220Z" fill="#061321" fill-opacity=".72" stroke="url(#edge)" stroke-width="8" stroke-linejoin="round"/>
 <path d="M0 -260L195 -186V-43C195 100 112 205 0 265C-112 205 -195 100 -195 -43V-186Z" fill="none" stroke="#35eee0" stroke-opacity=".58" stroke-width="3"/>
 <path d="M-92 -10L-20 62L93 -88" fill="none" stroke="#49f4df" stroke-width="17" stroke-linecap="round" stroke-linejoin="round" opacity="0"/>
 <path d="M-80 -52L-8 18L-80 88" fill="none" stroke="#70fff2" stroke-width="20" stroke-linecap="round" stroke-linejoin="round"/>
 <path d="M22 91H112" fill="none" stroke="#70fff2" stroke-width="20" stroke-linecap="round"/>
 <circle cx="0" cy="-315" r="8" fill="#9b8cff"/><circle cx="250" cy="-40" r="8" fill="#9b8cff"/><circle cx="-250" cy="-40" r="8" fill="#9b8cff"/>
</g>
<text x="1280" y="900" text-anchor="middle" font-family="JetBrains Mono,DejaVu Sans Mono,monospace" font-size="124" font-weight="bold" letter-spacing="2" fill="#eafaff">ZeroDay</text>
<text x="1280" y="968" text-anchor="middle" font-family="JetBrains Mono,DejaVu Sans Mono,monospace" font-size="31" letter-spacing="11" fill="#48e9df">THINK LIKE AN ATTACKER</text>
<g transform="translate(1940 535)">
 <text x="0" y="0" font-family="JetBrains Mono,DejaVu Sans Mono,monospace" font-size="76" letter-spacing="8" fill="#20d9e7">ZERO OS</text>
 <text x="6" y="58" font-family="JetBrains Mono,DejaVu Sans Mono,monospace" font-size="25" letter-spacing="4" fill="#b4d7e6">BUILT FOR SECURITY</text>
 <text x="0" y="132" font-family="JetBrains Mono,DejaVu Sans Mono,monospace" font-size="23" fill="#42e8d5">Hack   •   Analyze   •   Defend</text>
 <g font-family="JetBrains Mono,DejaVu Sans Mono,monospace" font-size="20" fill="#58e9e0">
  <text x="0" y="280">&gt; No system is safe</text>
  <text x="0" y="320">&gt; No network is secure</text>
  <text x="0" y="360">&gt; ZeroDay gives you the tools</text>
  <text x="0" y="400">&gt; to find the truth.</text>
 </g>
</g>
<g opacity=".45" font-family="JetBrains Mono,monospace" font-size="18" fill="#47d8cb">
 <text x="145" y="170">[ ZERODAY / ZEROOS DESKTOP ]</text><text x="145" y="205">STATUS: ONLINE</text>
 <text x="2210" y="1280">SECURE ENVIRONMENT</text><text x="2210" y="1315">KERNEL / LINUX</text>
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
MiscDefaultGeometry=96x26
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
background=/usr/share/zeroos/wallpaper.png
theme-name=ZeroDay-Dark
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
# ZERO//DAY AI agent (Python package) and its model server (CPU build of Ollama, pinned and verified)
install -d "$R/usr/lib/python3/dist-packages"
cp -a ../zeroday-ai/zeroday "$R/usr/lib/python3/dist-packages/zeroday"
find "$R/usr/lib/python3/dist-packages/zeroday" -name __pycache__ -prune -exec rm -rf {} +
cat > config/hooks/normal/0930-zeroday-ai.hook.chroot <<'AIHOOK'
#!/bin/bash
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get install -y zstd ca-certificates curl </dev/null
curl -fsSL --retry 3 -o /tmp/ollama.tar.zst https://github.com/ollama/ollama/releases/download/v0.40.26/ollama-linux-amd64.tar.zst
echo "af4d3fd9162092b20626fcf1c28903d45fffe4b32a58a10343121467122a802d  /tmp/ollama.tar.zst" | sha256sum -c -
tar --zstd -xf /tmp/ollama.tar.zst -C /usr --wildcards --exclude='lib/ollama/cuda*'
rm -f /tmp/ollama.tar.zst
ollama --version
python3 -c 'import zeroday.gui'
# the signature updater failed at boot; run `sudo freshclam` on demand instead
systemctl disable clamav-freshclam.service 2>/dev/null || true
AIHOOK
chmod 755 config/hooks/normal/0930-zeroday-ai.hook.chroot

# ZeroDay shell (sidebar, monitor, dock), top bar, GTK theme and wallpaper
cp -a ../overlay/. "$R/"
if [[ ${ZEROOS_PROFILE:-standard} == guardian ]]; then
  # The privileged package helper reads the same allowlist as the UI.
  printf '%s\n' '{"Defensive Pack":["lynis","aide","auditd","apparmor-utils","unhide"]}' > "$R/usr/share/zeroos/packs.json"
  rm -f "$R/etc/skel/Desktop/offensive.desktop"
fi
cp ../assets/wallpaper.png "$R/usr/share/zeroos/wallpaper.png"
chmod 755 "$R/usr/local/bin/zeroos-sidebar"

cat > "$R/etc/skel/.config/autostart/zeroos-sidebar.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=ZeroDay Desktop Sidebar
Comment=Persistent ZeroDay cybersecurity navigation
Exec=/usr/local/bin/zeroos-sidebar
OnlyShowIn=XFCE;
X-GNOME-Autostart-enabled=true
EOF
install -m 644 "$R/etc/skel/.config/autostart/zeroos-sidebar.desktop" "$R/etc/xdg/autostart/zeroos-sidebar.desktop"

cat > "$R/usr/local/bin/zeroos-display-setup" <<'DISPLAY'
#!/bin/sh
# Respect each connected monitor's preferred/native mode; never force a fixed resolution.
command -v xrandr >/dev/null 2>&1 || exit 0
for attempt in 1 2 3 4 5 6 7 8 9 10; do
    if xrandr --query 2>/dev/null | grep -q ' connected'; then
        xrandr --auto >/dev/null 2>&1 || true
        exit 0
    fi
    sleep 1
done
exit 0
DISPLAY
chmod 755 "$R/usr/local/bin/zeroos-display-setup"
cat > "$R/etc/skel/.config/autostart/zeroos-display-setup.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=ZeroOS Display Setup
Comment=Use connected monitors' preferred modes
Exec=/usr/local/bin/zeroos-display-setup
OnlyShowIn=XFCE;
X-GNOME-Autostart-enabled=true
EOF
install -m 644 "$R/etc/skel/.config/autostart/zeroos-display-setup.desktop" "$R/etc/xdg/autostart/zeroos-display-setup.desktop"

cat >> config/hooks/normal/0950-zeroos-native-menu.hook.chroot <<'HOOK3'
python3 -m py_compile /usr/local/bin/zeroos-sidebar /usr/local/bin/zeroos-open-tool /usr/local/lib/zeroos_layout.py
HOOK3
