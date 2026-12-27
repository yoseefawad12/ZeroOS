# ZeroOS

**ZeroOS** is an independent, Debian-based Linux live system focused on cybersecurity learning, authorized security testing, and defensive operations. It uses the Linux kernel and a customized Debian 13 (Trixie) live-build foundation.

> **Project status:** early development / experimental. The ISO is a bootable prototype, not a production-hardened operating system. Hardware compatibility, installer behavior, persistence, and every bundled tool still require testing.

## What is included

- Debian 13 (Trixie), amd64, live ISO hybrid image.
- XFCE desktop with a dark ZeroOS visual identity, custom wallpaper, Plank dock, and Conky system monitor.
- ZeroOS Hub: categorized launcher for offensive-security and defensive tools.
- Network and system utilities, browser, terminal, and graphical Wi-Fi/network support.
- A package manifest at `/usr/share/zeroos/tools.list`; packages unavailable during image creation are recorded in `/usr/share/zeroos/missing.txt`.
- Calamares installer package is included where available; installer branding and a complete install-to-disk workflow remain under validation.

## Build the ISO

Build on a clean Debian 13 (Trixie) amd64 machine or VM with internet access and sufficient disk space:

```bash
sudo apt-get update
sudo apt-get install -y git
git clone https://github.com/yoseefawad12/ZeroOS.git
cd ZeroOS
sudo bash build-zeroos.sh
```

The script creates the live-build workspace in `zeroos-build/`. The ISO is written there when the build completes.

## Boot and test

1. Test the ISO in a virtual machine first (QEMU, VirtualBox, or VMware).
2. Allocate at least 4 GB RAM and 2 CPU cores for a useful desktop test.
3. Verify networking, display resolution, audio, keyboard layout, Wi-Fi firmware, ZeroOS Hub, and the included tools.
4. Do not install to a physical disk until you have verified the installer and backed up important data.

GitHub Actions builds the ISO and runs an automated smoke test that inspects the filesystem and boots the image under QEMU. A successful smoke test confirms only that the image passed those automated checks; it is not a guarantee of compatibility with every physical machine.

## Repository layout

```text
.
├── .github/workflows/iso.yml    # ISO build pipeline
├── .github/workflows/test.yml   # ISO inspection and QEMU smoke test
├── build-zeroos.sh              # Live-build configuration and customization
└── README.md
```

## Use responsibly

ZeroOS includes dual-use security tools. Use them only on systems and networks you own or have explicit permission to assess. You are responsible for complying with applicable laws and engagement rules.

## Current limitations

- The desktop and tool launcher are a first release prototype; some tools may not be installed if their packages are unavailable in Debian repositories.
- The installer has not yet been validated end-to-end on physical hardware.
- Persistence, secure boot, signed update delivery, release signing, hardware-specific drivers, accessibility, and a formal security review are not yet complete.
- Tool availability depends on Debian package repositories and the build environment.

## Contributing

Please open an issue with reproducible steps, logs, hardware/VM details, and the expected behavior. Pull requests should include a concise description and test evidence.
