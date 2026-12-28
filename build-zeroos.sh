#!/bin/bash
# ZeroOS 1.1 — شغّله على Debian 13:  sudo bash build-zeroos.sh
set -euo pipefail
[ "$EUID" -eq 0 ] || { echo "شغّل السكريبت بـ sudo"; exit 1; }
. /etc/os-release
[ "${VERSION_CODENAME:-}" = trixie ] || { echo "محتاج Debian 13 (trixie)"; exit 1; }

apt-get update
apt-get install -y live-build wget cpio ca-certificates
mkdir -p zeroos-build && cd zeroos-build
lb config \
  --distribution trixie --architectures amd64 \
  --archive-areas "main contrib non-free non-free-firmware" \
  --binary-images iso-hybrid \
  --iso-volume ZeroOS --iso-application ZeroOS \
  --bootappend-live "boot=live components username=zero user-fullname=ZeroOS hostname=zeroos"

R=config/includes.chroot
XF=$R/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml
mkdir -p config/package-lists config/hooks/normal $R/usr/share/zeroos $R/usr/local/bin \
  $R/etc/skel/Desktop $R/etc/skel/.config/autostart $XF

# ===== النظام الأساسي والواجهة =====
tr ' ' '\n' > config/package-lists/zeroos.list.chroot <<'EOF'
xorg xfce4 xfce4-terminal lightdm lightdm-gtk-greeter gnome-themes-extra
network-manager network-manager-gnome sudo curl git gh firefox-esr plank conky-all htop btop gparted pavucontrol xfce4-power-manager xfce4-taskmanager
python3-gi gir1.2-gtk-3.0 papirus-icon-theme fonts-noto-core librsvg2-common
calamares calamares-settings-debian
firmware-linux firmware-iwlwifi firmware-realtek firmware-atheros
EOF

# ===== الأدوات: القسم|الحزمة|الأمر|النوع|الوصف  (ضيف سطر = أداة جديدة) =====
cat > $R/usr/share/zeroos/tools.list <<'EOF'
off|nmap|nmap|cli|فحص الشبكات والمنافذ
off|masscan|masscan|cli|فحص منافذ سريع
off|sqlmap|sqlmap|cli|اختبار SQL Injection
off|nikto|nikto|cli|فحص سيرفرات الويب
off|gobuster|gobuster|cli|اكتشاف المسارات
off|ffuf|ffuf|cli|Fuzzing للويب
off|whatweb|whatweb|cli|التعرف على تقنيات الموقع
off|hydra|hydra|cli|اختبار كلمات المرور أونلاين
off|john|john|cli|كسر الهاشات
off|hashcat|hashcat|cli|كسر الهاشات بالـ GPU
off|aircrack-ng|aircrack-ng|cli|اختبار شبكات Wi-Fi
off|wifite|wifite|cli|أتمتة اختبار Wi-Fi
off|bettercap|bettercap|cli|اختبار MITM
off|hping3|hping3|cli|صناعة الحزم
def|wireshark|wireshark|gui|تحليل حركة الشبكة
def|tcpdump|tcpdump|cli|التقاط الحزم
def|gufw|gufw|gui|الجدار الناري
def|fail2ban|fail2ban-client|cli|صد محاولات التخمين
def|suricata|suricata|cli|كشف التسلل IDS
def|lynis|lynis|cli|تدقيق أمان النظام
def|rkhunter|rkhunter|cli|كشف الـ Rootkits
def|chkrootkit|chkrootkit|cli|فحص Rootkits
def|clamav|clamscan|cli|مضاد فيروسات
def|aide|aide|cli|مراقبة سلامة الملفات
def|yara|yara|cli|تحليل البرمجيات الخبيثة
def|auditd|auditctl|cli|مراقبة أحداث النظام
def|sleuthkit|fls|cli|التحليل الجنائي الرقمي
def|testdisk|testdisk|cli|استرجاع البيانات
def|keepassxc|keepassxc|gui|مدير كلمات المرور
EOF

# ===== واجهة ZeroOS Hub =====
cat > $R/usr/local/bin/zeroos-hub <<'EOF'
#!/usr/bin/python3
import shutil, subprocess, sys, gi
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk, Gdk

PATHS = "/usr/local/bin:/usr/bin:/bin:/usr/local/sbin:/usr/sbin:/sbin"
with open("/usr/share/zeroos/tools.list", encoding="utf-8") as f:
    TOOLS = [l.strip().split("|") for l in f if l.strip() and not l.startswith("#")]

CSS = b"""
window, scrolledwindow, viewport, stack { background: #0d1117; }
label { color: #e6edf3; }
.title { font-size: 30px; font-weight: bold; color: #42e8d5; }
button { background: #161b22; color: #e6edf3; border: 1px solid #30363d;
         border-radius: 8px; padding: 10px; box-shadow: none; text-shadow: none; }
button:hover { border-color: #42e8d5; }
button:disabled { opacity: 0.4; }
button.off { border-bottom: 3px solid #f85149; }
button.def { border-bottom: 3px solid #58a6ff; }
stackswitcher button:checked { background: #174e59; border-color: #42e8d5; }
"""

def run(cmd, kind):
    if kind == "gui":
        subprocess.Popen([cmd])
    else:
        sh = f"export PATH={PATHS}; {cmd} --help; echo; exec bash"
        subprocess.Popen(["xfce4-terminal", "--title=" + cmd, "-x", "bash", "-c", sh])

def grid(section):
    flow = Gtk.FlowBox(selection_mode=Gtk.SelectionMode.NONE, homogeneous=True,
                       min_children_per_line=4, max_children_per_line=4,
                       row_spacing=10, column_spacing=10, valign=Gtk.Align.START)
    for sec, _, cmd, kind, desc in TOOLS:
        if sec != section:
            continue
        button, box = Gtk.Button(), Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        name = Gtk.Label()
        name.set_markup(f"<b>{cmd}</b>")
        box.add(name)
        box.add(Gtk.Label(label=desc))
        button.add(box)
        button.get_style_context().add_class(section)
        button.set_sensitive(shutil.which(cmd, path=PATHS) is not None)
        button.connect("clicked", lambda _, c=cmd, k=kind: run(c, k))
        flow.add(button)
    scroll = Gtk.ScrolledWindow()
    scroll.add(flow)
    return scroll

css = Gtk.CssProvider()
css.load_from_data(CSS)
Gtk.StyleContext.add_provider_for_screen(Gdk.Screen.get_default(), css,
                                         Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
win = Gtk.Window(title="ZeroOS Hub")
win.set_default_size(900, 620)
win.set_border_width(18)
root = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=14)
top = Gtk.Box(spacing=12)
title = Gtk.Label(label="ZeroOS")
title.get_style_context().add_class("title")
gh = Gtk.Button.new_with_label("GitHub")
gh.connect("clicked", lambda _: subprocess.Popen(["xdg-open", "https://github.com"]))
top.pack_start(title, False, False, 0)
top.pack_end(gh, False, False, 0)
stack = Gtk.Stack()
stack.add_titled(grid("off"), "off", "الأدوات الهجومية")
stack.add_titled(grid("def"), "def", "الأدوات الدفاعية")
root.add(top)
root.add(Gtk.StackSwitcher(stack=stack, halign=Gtk.Align.CENTER))
root.pack_start(stack, True, True, 0)
root.add(Gtk.Label(label="ZeroOS Cybersecurity Workstation  •  استخدم الأدوات بإذن صريح فقط"))
win.add(root)
win.connect("destroy", Gtk.main_quit)
win.show_all()
if len(sys.argv) > 1:
    stack.set_visible_child_name(sys.argv[1])
Gtk.main()
EOF

# ===== أيقونات سطح المكتب =====
launcher() { printf '[Desktop Entry]\nType=Application\nName=%s\nExec=%s\nIcon=%s\nTerminal=false\n' "$2" "$3" "$4" > "$R/etc/skel/Desktop/$1.desktop"; }
launcher offensive "أدوات الهجوم" "zeroos-hub off" security-low
launcher defensive "أدوات الدفاع" "zeroos-hub def" security-high
launcher github "GitHub" "xdg-open https://github.com" web-browser

# ===== الخلفية والثيم =====
cat > $R/usr/share/zeroos/wallpaper.svg <<'EOF'
<svg xmlns="http://www.w3.org/2000/svg" width="1920" height="1080" viewBox="0 0 1920 1080">
<defs>
 <linearGradient id="bg" x2="1" y2="1"><stop stop-color="#080d18"/><stop offset=".55" stop-color="#10172a"/><stop offset="1" stop-color="#071c24"/></linearGradient>
 <radialGradient id="glow"><stop stop-color="#16d9c5" stop-opacity=".22"/><stop offset="1" stop-color="#16d9c5" stop-opacity="0"/></radialGradient>
 <pattern id="grid" width="48" height="48" patternUnits="userSpaceOnUse"><path d="M48 0H0V48" fill="none" stroke="#42e8d5" stroke-opacity=".08" stroke-width="1"/></pattern>
</defs>
<rect width="1920" height="1080" fill="url(#bg)"/><rect width="1920" height="1080" fill="url(#grid)"/>
<circle cx="1450" cy="330" r="520" fill="url(#glow)"/>
<path d="M980 0L1920 0 1920 1080 1320 1080 900 600Z" fill="#6d4aff" opacity=".045"/>
<g fill="none" stroke="#42e8d5" stroke-opacity=".5"><circle cx="1450" cy="330" r="230" stroke-width="2"/><circle cx="1450" cy="330" r="270" stroke-dasharray="5 16"/><path d="M1180 330h540M1450 60v540" stroke-opacity=".2"/></g>
<text x="120" y="820" font-family="monospace" font-size="112" font-weight="bold" fill="#42e8d5">ZeroOS</text>
<text x="128" y="880" font-family="monospace" font-size="26" letter-spacing="8" fill="#a4b5c8">CYBERSECURITY WORKSTATION</text>
<path d="M128 920h520" stroke="#42e8d5" stroke-width="3" opacity=".7"/>
</svg>
EOF

cat > $XF/xsettings.xml <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xsettings" version="1.0">
  <property name="Net" type="empty">
    <property name="ThemeName" type="string" value="Adwaita-dark"/>
    <property name="IconThemeName" type="string" value="Papirus-Dark"/>
  </property>
</channel>
EOF

cat > $R/usr/local/bin/zeroos-firstrun <<'EOF'
#!/bin/sh
[ -e "$HOME/.config/zeroos-done" ] && exit 0
sleep 5
for f in "$HOME"/Desktop/*.desktop; do
  chmod +x "$f"
  gio set -t string "$f" metadata::xfce-exe-checksum "$(sha256sum "$f" | cut -d' ' -f1)"
done
for m in $(xrandr --query | awk '/ connected/{print $1}'); do
  for w in 0 1 2 3; do
    xfconf-query -c xfce4-desktop -p "/backdrop/screen0/monitor$m/workspace$w/last-image" -n -t string -s /usr/share/zeroos/wallpaper.svg
  done
done
xfdesktop --reload
touch "$HOME/.config/zeroos-done"
EOF
printf '[Desktop Entry]\nType=Application\nName=ZeroOS setup\nExec=zeroos-firstrun\n' > $R/etc/skel/.config/autostart/zeroos.desktop
chmod +x $R/usr/local/bin/*


# ===== Dock and live system monitor =====
cat > $R/usr/share/zeroos/conky.conf <<'EOF'
conky.config = {
  alignment = 'top_right', background = false, border_width = 0,
  cpu_avg_samples = 2, default_color = 'd9f7f3', double_buffer = true,
  draw_borders = false, draw_graph_borders = false, draw_outline = false,
  draw_shades = false, gap_x = 34, gap_y = 42, maximum_width = 310,
  net_avg_samples = 2, no_buffers = true, own_window = true,
  own_window_argb_visual = true, own_window_argb_value = 145,
  own_window_class = 'Conky', own_window_type = 'desktop',
  own_window_hints = 'undecorated,below,sticky,skip_taskbar,skip_pager',
  update_interval = 2, use_xft = true, xftalpha = 1,
  font = 'DejaVu Sans Mono:size=10', color1 = '42e8d5', color2 = '9b8cff'
};
conky.text = [[
${color1}ZEROOS / SYSTEM STATUS${color}
${hr 1}${color2}HOST${color}  $nodename
${color2}UPTIME${color}  $uptime
${color2}KERNEL${color}  $kernel

${color1}PROCESSOR${color}
$cpu  ${cpubar 6}
$freq_g GHz  |  $loadavg

${color1}MEMORY${color}
$mem / $memmax  ($memperc%)
${membar 6}

${color1}STORAGE${color}
$fs_used / $fs_size  ($fs_used_perc%)
${fs_bar 6 /}

${color1}NETWORK${color}
Down: ${downspeedf}  Up: ${upspeedf}
${hr 1}${color2}ZEROOS SECURITY ENVIRONMENT${color}
]];
EOF
cat > $R/etc/skel/.config/autostart/plank.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=ZeroOS Dock
Exec=plank
OnlyShowIn=XFCE;
X-GNOME-Autostart-enabled=true
EOF
cat > $R/etc/skel/.config/autostart/conky.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=ZeroOS System Monitor
Exec=conky --config=/usr/share/zeroos/conky.conf
OnlyShowIn=XFCE;
X-GNOME-Autostart-enabled=true
EOF

# ===== شاشة الإقلاع =====
cp -a /usr/share/live/build/bootloaders config/
find config/bootloaders -type f -name 'splash*.svg*' | while read -r f; do
cat > "$f" <<'EOF'
<svg xmlns="http://www.w3.org/2000/svg" width="640" height="480">
<rect width="640" height="480" fill="#0d1117"/>
<text x="320" y="120" font-family="monospace" font-size="72" fill="#42e8d5" text-anchor="middle">ZeroOS</text>
<text x="320" y="165" font-family="monospace" font-size="20" fill="#9b8cff" text-anchor="middle">Cyber Security Linux</text>
</svg>
EOF
done

# ===== تثبيت الأدوات (أي أداة غير متاحة تتسجل ولا توقف البناء) =====
cat > config/hooks/normal/0900-zeroos.hook.chroot <<'EOF'
#!/bin/sh
export DEBIAN_FRONTEND=noninteractive
apt-get update
: > /usr/share/zeroos/missing.txt
for p in $(grep -v '^#' /usr/share/zeroos/tools.list | cut -d'|' -f2); do
  apt-get install -y "$p" </dev/null || echo "$p" >> /usr/share/zeroos/missing.txt
done
sed -i 's/^PRETTY_NAME=.*/PRETTY_NAME="ZeroOS 1.1"/; s/^NAME=.*/NAME="ZeroOS"/' /usr/lib/os-release
[ -f /etc/ufw/ufw.conf ] && sed -i 's/^ENABLED=.*/ENABLED=yes/' /etc/ufw/ufw.conf
systemctl disable suricata 2>/dev/null || true
d=/usr/share/applications/calamares-install-debian.desktop
[ -f "$d" ] && sed -i '/^Name\[/d; s/^Name=.*/Name=Install ZeroOS/' "$d"
b=/etc/calamares/branding/debian/branding.desc
[ -f "$b" ] && sed -i -E 's/^( *(productName|shortProductName): *).*/\1ZeroOS/; s/^( *(versionedName|shortVersionedName): *).*/\1ZeroOS 1.0/' "$b"
icon=$(find /usr/share/icons/Papirus/64x64/apps -name 'github*.svg' | sort | tail -n1)
[ -n "$icon" ] && sed -i "s|^Icon=.*|Icon=$icon|" /etc/skel/Desktop/github.desktop
exit 0
EOF
chmod +x config/hooks/normal/0900-zeroos.hook.chroot

# Apply the integrated ZeroOS desktop, menus, launchers, and tool catalog
bash ../zeroos-customize.sh

lb build 2>&1 | tee build.log
echo "تم. ملف الـ ISO:"; ls -lh "$PWD"/*.iso
