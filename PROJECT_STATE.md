# PROJECT_STATE — ZERO//DAY OS

Last updated: 2026-12-31. Last verified ISO: build run 52907439433. Working branch: `zeroday-os` (desktop/mockup + ZERO//DAY AI + default branch test commits).

## Branch audit
| Branch | Content |
|---|---|
| `zeroday-os` | unified work; build the ISO from here |
| `desktop/mockup` | mockup desktop (included) |
| `redesign/pro-cyber-desktop` | earlier redesign (included) |
| `yoseefawad12/dosattacks` (default) | boot-test commits (merged; capture step fixed to use KVM). Behind `zeroday-os`: merge needs the owner's approval |
| `codex/zeroos-ci-fix` | Plank/Conky desktop, superseded by the GTK shell; not merged |

## Roadmap (owner's ZERO//DAY OS plan)
| Phase | State |
|---|---|
| 1 Audit and foundation | branches unified; default-branch test fix waits for the merge |
| 2 Desktop | sidebar, dock with Windows-style taskbar, top bar, monitor, wallpaper done; launcher, unified search, control center, notifications not started |
| 3 Original apps | Dashboard (tool grid), ZERO//DAY AI window and Tool Manager (8 optional packs); Control Center, Tool Manager, Security Center, Performance, Update Manager, Terminal, Store not started |
| 4 Security arsenal | core tools installed; optional packs defined in `packs.json` (only Network Pack install tested) |
| 5 Performance and security | not started (no SBOM, no update signing, no measurements against other distros) |
| 6 Installer and ISO | ISO builds and boots in QEMU (BIOS); install to disk and UEFI untested |
| 7 Commercial | not started |

## ZERO//DAY AI
- Code in `zeroday-ai/`; installed to `dist-packages`, commands `zeroday` and `zeroday-gui`.
- Model server: Ollama 0.40.26 CPU build (CUDA libraries excluded), checksum verified, started on demand as the user.
- Model is downloaded on first use (<6 GB, or live session under 7 GB: qwen3.5:0.8b; <12 GB: 2b; else 4b).
- Verified inside the ISO (8 GB VM): model download, listening-ports task, 14 tokens/s with 2b.
- Next: CISA KEV / NVD intelligence, Security Guardian, repair engine.

## Known problems
- Packs installed in a live session are lost on reboot. Tool Manager removal and the password prompt on an installed system are untested.
- Small models write weak Arabic and can draw wrong conclusions; trust the evidence block.
- Not in the ISO: wapiti, mitmproxy, kismet, snort, radare2.
- Some build inputs are unpinned (SET git HEAD, Metasploit and VSCodium apt repositories).
- Live session has passwordless sudo; the agent never uses it for changes.
