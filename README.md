# ZeroOS

**ZeroOS** is an experimental Debian-based cybersecurity workstation for authorized security testing, defensive operations, digital forensics, and security research.

## Desktop direction

The redesigned desktop uses XFCE as the actual system environment, with a persistent ZeroOS sidebar dock, cascading system menus, a bottom quick dock, a custom cyber-security wallpaper, translucent dark styling, and a tuned terminal profile. The sidebar is started automatically with the desktop; it is not a separate launcher window that the user must open.

The persistent **ZERO OS** sidebar provides Dashboard, Offensive Security, Defensive Security, Digital Forensics, OSINT Intelligence, GitHub, Terminal, File Manager, and System Settings. Each security section opens a cascading tool menu. The **ZeroOS Security** application menu is also available from the desktop menu and is organized into:
- Recon
- Web Security
- Wireless
- Password Auditing
- Network Analysis
- Blue Team
- Digital Forensics
- Reverse Engineering
- System
- Development

Menu entries are generated only when their executable exists in the built image. Command-line tools open in the system terminal; graphical tools launch as desktop applications.

## Included tool families

The curated package list targets Debian 13 repositories and includes tools such as Nmap, Masscan, ARP Scan, SQLmap, Nikto, Gobuster, FFUF, WhatWeb, Wapiti, Aircrack-ng, Wifite, Reaver, Kismet, Bettercap, Hydra, John the Ripper, Hashcat, Wireshark, TShark, Tcpdump, Suricata, Snort, Fail2ban, Lynis, ClamAV, YARA, AIDE, Sleuth Kit, TestDisk, Foremost, Binwalk, GDB, Radare2, Git, and GitHub CLI.

Package availability can vary with Debian repositories. The image records packages that could not be installed in `/usr/share/zeroos/missing.txt`; a tool is not advertised in the native menu unless its executable is present.

## GitHub access

Git and GitHub CLI are included. GitHub CLI must be authenticated by the person using the system; open **GitHub CLI Login** from the Development menu and complete `gh auth login`. No personal token or account credentials are embedded in the ISO. The GitHub desktop entry opens github.com in the browser.

## Build

Build on a clean Debian 13 (Trixie) amd64 machine or VM with internet access and sufficient disk space:

```bash
sudo apt-get update
sudo apt-get install -y git
git clone https://github.com/yoseefawad12/ZeroOS.git
cd ZeroOS
sudo bash build-zeroos.sh
```

The build creates the live-build workspace in `zeroos-build/` and writes the hybrid ISO there.

GitHub Actions builds the ISO and runs filesystem checks plus a headless QEMU live-boot smoke test. A passing smoke test does not prove compatibility with all physical hardware or that every optional tool works correctly.

## First boot and safety

1. Test the ISO in a virtual machine before installing it on hardware.
2. Allocate at least 4 GB RAM and 2 CPU cores for a useful desktop test.
3. Verify display, network, Wi-Fi firmware, terminal, menu launchers, and the tools you intend to use.
4. Do not install to a physical disk until you have verified the installer and backed up important data.

ZeroOS is an experimental prototype, not a production-hardened operating system. Installer behavior, persistence, secure boot, signed update delivery, hardware compatibility, and a full security review remain future work.

Use dual-use security tools only on systems and networks you own or have explicit permission to assess. You are responsible for complying with applicable laws and engagement rules.
