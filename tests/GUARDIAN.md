# Guardian verification

## Checks without a VM

Use Python 3.11 or later from the repository root.

```sh
python -m unittest discover -s tests -p test_install_control.py -v
cd zeroday-ai
python -m unittest -v
python -m zeroday check --text
```

The first suite uses a simulated installer. The second covers offline checks and assistant
behavior. [ZERO//DAY AI](../.github/workflows/zeroday-ai.yml) also runs a Debian 13 report
and checks a real local model's recorded call to `security_check`. A successful call does
not guarantee the model's interpretation is correct.

## Live desktop

The [Guardian preview workflow](../.github/workflows/guardian.yml) builds in a fresh Debian 13
container, verifies the ISO checksum, compares the installed report modules to source and
starts a 4 GB QEMU VM with no network. The desktop job reads the report heading in a screenshot.
Inspect the screenshots, OCR text, tool catalog and optional missing packages in
`ZeroOS-Guardian-desktop`. A successful image job alone does not establish that the desktop booted.

## Disk installation

Use only a disposable VM. The [installer workflow](../.github/workflows/test-install.yml)
creates its own empty 30 GB virtual disk with networking disabled. It requires the numeric ID of a successful ISO
build in this repository. When the workflow is available for manual dispatch, supply it as
`build_run_id`. On a branch where dispatch is unavailable, an authorized maintainer can
start the test by creating a dedicated ref named `verify-install/<build_run_id>` from the
tested code. This is a separate, interactive run with a 100-minute controller deadline.

The controller reads only the `cmd.txt` file from `control-install-<run_id>-<attempt>`,
using the **installer** run's ID and attempt. These are public Git commits. Use disposable
test data. Use the command `test-pass` in password fields. It types a disposable value
generated on the runner and reused only for that VM session. Never enter real credentials.
The first line is a strictly increasing positive
sequence number. Use the commands in [remote_vm.py](remote_vm.py), one per line. Each
numbered batch creates a new preview artifact. Wait for its screenshot and acknowledgement
before sending another batch.

When the installer has finished, start the disk-only boot in a new batch, for example

```text
10
disk
sleep 90
```

Inspect `install-preview-<attempt>-10`. Confirm only when the installed desktop or login
screen is visible. If the screen is still loading, send a higher sequence number with an
additional wait and inspect the new preview. For a successful boot shown in preview 10,
the next batch contains exactly

```text
11
confirm-boot 10
```

A blank screenshot, a stale confirmation, an explicit abort or a timeout cannot count as
success. The VM also checks its inserted media and writes `disk-boot.json` only if
the test disk is the sole medium. The person reviewing the screenshot must distinguish a working login screen from
a nonblank error screen. The final screenshots and acknowledgement are stored in the
run's `ZeroOS-install-report-<attempt>` artifact. The controller does not push to the repository.
