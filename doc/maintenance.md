# Maintenance

Releasing a build, updating the bundled usbboot gadget, and taking changes
from upstream Raspberry Pi Imager.

## Releasing

```mermaid
flowchart LR
    A["Bump<br/>cytron-version.txt"] --> B["Full test suite"]
    B -- fail --> A2["Fix"] --> B
    B -- pass --> C["Clean build<br/>-Installer<br/>(signing machine)"]
    C --> D["signtool verify<br/>installer + both exes"]
    D -- mismatch --> C
    D -- ok --> E["Hardware checklist<br/>CM4 + CM5"]
    E -- fail --> A2
    E -- pass --> F["Commit + tag<br/>v&lt;version&gt;"]
    F --> G["Publish installer<br/>+ SBOMs"]
```

1. **Version.** Edit `src/cytron-version.txt` (for example `1.0.0`, `1.1.0-beta`).
   The leading `X.Y.Z` must increase, or Windows upgrades may not replace
   the old install.
2. **Tests.** Build and run the suite ([testing.md](testing.md)). Everything
   must pass or skip with a stated reason.
3. **Build the signed installer** on the machine that holds the Cytron
   code-signing certificate:
   ```powershell
   Remove-Item -Recurse -Force build    # a clean configure picks up option changes
   powershell -ExecutionPolicy Bypass -File build-windows.ps1 -Installer
   ```
4. **Check the signatures** on the installer and on both executables:
   ```powershell
   signtool verify /pa /v build\installer\cytron-cm-imager_<version>.exe
   signtool verify /pa build\deploy\cytron-cm-imager.exe
   signtool verify /pa build\deploy\rpi-imager-writer.exe
   ```
   Both executables must be signed by the same certificate. If they aren't,
   the writer helper refuses the app and nothing can be written.
5. **Hardware checks**: the list under "On real hardware" in
   [testing.md](testing.md), using the installer you just built, on a clean
   Windows machine.
6. **Tag and publish.** Commit, then `git tag v<version>`. Publish the
   installer with its `.spdx.json` and `.cdx.json` SBOMs, which list every
   bundled component with its version and licence.

## Updating the usbboot mass-storage gadget

```mermaid
flowchart TD
    A["Pick usbboot commit"] --> B["Download boot.img, config.txt<br/>and firmware/bootfiles.bin<br/>from that commit"]
    B --> C["Copy into<br/>src/usbboot/mass-storage-gadget64/"]
    C --> D["Update USBBOOT_MSD_PINNED_BASE<br/>and MSD_*_SHA256 in firmware_manager.h"]
    D --> E{"firmware_manager_test [msd]<br/>passes?"}
    E -- no --> D
    E -- yes --> F["Flash a CM4 and a CM5"]
    F --> G["Commit"]
```

The gadget (`src/usbboot/mass-storage-gadget64/`) is a Linux kernel and
initramfs that runs on the module. Its files must come from **one usbboot
commit**. The download fallback is pinned to that commit and its hashes.

1. Pick a commit in <https://github.com/raspberrypi/usbboot> and copy from it:
   - `mass-storage-gadget64/boot.img`
   - `mass-storage-gadget64/config.txt`
   - `firmware/bootfiles.bin` → saved as `mass-storage-gadget64/bootfiles.bin`

   Use the raw URLs (`https://github.com/raspberrypi/usbboot/raw/<commit>/<path>`).
   In the repo, `mass-storage-gadget64/bootfiles.bin` is a symlink, so don't
   fetch that path.
2. In `src/rpiboot/firmware_manager.h`, update `USBBOOT_MSD_PINNED_BASE` to
   the commit, and `MSD_BOOT_IMG_SHA256`, `MSD_BOOTFILES_SHA256`,
   `MSD_CONFIG_TXT_SHA256` to:
   ```
   sha256sum src/usbboot/mass-storage-gadget64/boot.img src/usbboot/mass-storage-gadget64/bootfiles.bin src/usbboot/mass-storage-gadget64/config.txt
   ```
3. Run `firmware_manager_test "[msd]"`. *"The pinned hashes match the gadget
   bundled with the app"* fails if steps 1 and 2 disagree.
4. Do the hardware checks on CM4 **and** CM5.

Current pin: `c0b45559946699df7fc9af747af5c6e674b9794b` (2026-11-23).

## Taking changes from upstream Raspberry Pi Imager

```mermaid
%%{init: {'gitGraph': {'mainBranchName': 'upstream'}}}%%
gitGraph
    commit id: "rpi-imager vX (fork point)"
    branch main
    commit id: "Baseline (as found)"
    commit id: "Audit fixes"
    commit id: "Docs + skills"
    checkout upstream
    commit id: "rpi-imager vY"
    checkout main
    branch sync
    merge upstream
    commit id: "keep CM flow + identity"
    commit id: "tests + hardware pass"
    checkout main
    merge sync
```

`upstream` is Raspberry Pi Imager; `main` is this repository. The fork point on the left is the goal. Today the baseline commit has no
upstream parent, so the first sync has to establish it (see below).

The repository's first commit imports this tree as it was found, without
upstream history. Before the first merge, find the upstream tag this fork
was based on and record it here. Then:

1. Add the remote: `git remote add upstream https://github.com/raspberrypi/rpi-imager.git && git fetch upstream --tags`.
2. Make a branch and merge the new upstream tag into it.
3. Resolve conflicts. Keep Cytron's side in every file listed under "What
   differs from upstream" in [architecture.md](architecture.md), and keep
   the identity values (`cytron-cm-imager.exe`, "Cytron Technologies",
   `CytronCMImagerMutex`, telemetry/update defaults OFF).
4. Watch for upstream changes to `src/rpiboot/`, `rpibootthread.*`,
   `drivelistmodel.*`, `StorageSelectionStep.qml`, `DeviceSelectionStep.qml`
   and `WizardContainer.qml`. The Compute Module flow is built on them.
5. Run the whole suite and the hardware checks before merging the branch.

## Changing the product identity

Identity strings live in one place each:

| What | Where |
|---|---|
| Publisher, signer O=, client exe name, trusted thumbprints | `src/cmake/rpi_imager_identity.cmake` |
| Exe output name | `src/CMakeLists.txt` (`OUTPUT_NAME "cytron-cm-imager"`) |
| Window title, dialogs, messages | QML/C++ strings containing "Cytron CM Imager" |
| Organisation/app name (settings location) | `src/main.cpp`, `src/cli.cpp` |
| Installer name, AppId, install folder | `src/windows/rpi-imager.iss.in` |
| Single-instance mutex | `src/windows/platformquirks_windows.cpp` |
| Icons | `src/icons/` (`rpi-imager.ico`, `cytron_logo_*.png`) |

**Never change the installer `AppId`.** It's how Windows recognises an
upgrade. Changing the client exe name or signer organisation also has to
match the signing certificate (see [building.md](building.md)).

## Tools

| Tool | Use |
|---|---|
| `tools/os-list/create_local_json.py` | Build an OS list JSON for local images, for use with `--repo`. Checked against `tools/os-list/os-list-schema.json`; `os-sublist-example.json` shows the format. |
| `tools/performance/analyse_performance.py` | Turn a performance report exported from the app into an HTML report with charts (`pip install matplotlib numpy`). `example-performance-data.json` is a sample input. |
