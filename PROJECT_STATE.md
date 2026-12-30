# PROJECT_STATE — ZERO//DAY AI on ZeroOS

Last updated: 2026-12-30. Branch: `zeroday-ai` (based on `desktop/mockup`, the branch of the last verified ISO).

## Phase status
| Phase | State |
|---|---|
| 1 Inspect ZeroOS | done (engineering report delivered) |
| 2 AI Core | done, unit-tested on Linux and Windows |
| 3 Local models | done: Ollama + OpenAI-compatible provider (the latter not tested against a live endpoint) |
| 4 Agent + tool calling | done, tested end to end with qwen3.5:2b on CPU in Debian 13 |
| 5 Cyber intelligence | not started |
| 6 Memory | partial: task history with search, delete, export. No intel / repair memory yet |
| 7 Security tools | partial: 12 tools registered; only port_scan and security_check run with a real model |
| 8 ZeroOS integration | not started (the ISO does not include the agent yet) |
| 9 Guardian, 10 Repair, 11 Dashboard/API, 12 Full test, 13 ISO | not started |

## Decisions
- Stdlib-only core; a small explicit agent loop instead of LangGraph until branching workflows need it.
- Default model by RAM (`config.default_model`): <6 GB 0.8b, <12 GB 2b, else 4b.
- Privileged actions will go through a separate helper with an allowlist and polkit (Phase 8/10).
- Do not bake model weights into the ISO; download on first run.

## Measured (GitHub runner, 4 CPU cores, not the target laptop)
- qwen3.5:2b: 2.5 GB loaded at 8k context, ~13 tokens/s, 24-61 s per task.

## Known problems
- The 2b model writes weak Arabic and once inflated an `info` finding to "critical" (the evidence block now shows real severities).
- The 2b model wrongly concluded from a loopback scan that ports were unreachable from outside (port 22 listens on all interfaces). The evidence block now adds a note; answers still need checking.
- `scope` only accepts IP addresses/CIDR, not host names.
- `stop` takes effect between steps, not during a model reply (Ctrl-C does).
- Audit log detects edits but a user with write access can rewrite the whole chain.
- ZeroOS live session has passwordless sudo: the agent must not be run as root.
- ISO build installs some tools unpinned (SET from git HEAD, Metasploit/VSCodium apt repos).

## Next
1. Phase 5: CISA KEV + NVD updater with source, dates, confidence; match against installed packages.
2. Phase 8: install the package and a pinned Ollama into the ISO; add a ZERO//DAY AI entry to the sidebar.
3. Try qwen3.5:4b for Arabic quality and measure on the i7-8650U laptop.

## Run the tests
`cd zeroday-ai && python -m unittest -v`; CI: `.github/workflows/zeroday-ai.yml` (transcript on branch `report-ai`).
