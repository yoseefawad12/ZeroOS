# ZERO//DAY AI

Local-first cybersecurity agent. Python 3.11+, no third-party dependencies.

```bash
curl -fsSL https://ollama.com/install.sh | sh     # model server
ollama pull qwen3.5:2b                            # about 2.5 GB of RAM when loaded
cd zeroday-ai
python3 -m zeroday doctor                         # is everything ready?
python3 -m zeroday check                          # security checks, no model needed
python3 -m zeroday check --text                   # readable summary, highest severity first
python3 -m zeroday ask "افحص المنافذ المفتوحة"
python3 -m zeroday chat
```

Other commands: `tools`, `history`, `forget ID`, `export`, `audit`, `stop`.

## Local report

`check` does not load AI settings, start Ollama, open the history database or apply repairs.
The default JSON response contains `findings` and `skipped`. Exit code zero means the report
was produced. Review both arrays before drawing a conclusion. Outside Linux the local checks
are reported as unavailable. Windows can still run the offline tests with simulated Linux data.

AppArmor checks the kernel enable flag. UFW checks the configured boot preference. Neither
check verifies the full running policy. The SSH check reads the main configuration and flags
unevaluated includes or conditional sections. Partial permission and TCP table reads keep valid
evidence. The display and model evidence both identify skipped checks. Large model inputs
retain titles and severities with a notice directing you to the full local report.

The Guardian image restricts the agent to read-only tools. Other commands and settings below
refer to the standard installation.

## Safety model
- The model never gets a shell. It picks a registered tool; the program validates the arguments and builds the command.
- `read` tools run; `scan` tools only against `scope` (default: this machine); `change` tools need you to type `yes`.
- Runs as your normal user. Nothing here calls sudo to change the system.
- Bounded steps and tool calls, per-tool timeout, stop command, hash-chained audit log.
- The "Evidence" block under each answer is written by the program. Trust it over the model's wording.

## Settings (`~/.config/zeroday/config.json`)
`provider` (`ollama` or `openai`), `base_url`, `model`, `context`, `max_steps`, `max_tool_calls`,
`tool_timeout`, `scope`, `data_dir`. An external provider's key is read from `ZERODAY_API_KEY`.

Add a tool: one `Tool(...)` entry in `zeroday/tools.py`.
