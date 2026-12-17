# Testing

The suite is upstream's (Catch2 for C++, QtQuickTest for QML) plus cases for
the Compute Module flow. Nothing in the ordinary run writes to a disk or needs
a board.

## Build and run

```powershell
cmake -S src -B build-test -G Ninja -DQt6_ROOT=<qt>\mingw_64 -DMINGW64_ROOT=<mingw> `
      -DBUILD_TESTING=ON -DENABLE_TELEMETRY=OFF
cmake --build build-test --parallel 4
ctest --test-dir build-test -j4 --output-on-failure
```

Use a separate build folder (`build-test`) so the release `build\` stays as
`build-windows.ps1` configured it. An unsigned test build can't use the
elevated writer helper; tests that need it skip with a reason.

Many cases build their fixtures with command-line tools and skip when those
are missing. The suite still passes without them, but covers less:

- **Git for Windows** (`tar`, `gzip`, `bzip2`, `openssl`, `ssh-keygen`, `dd`,
  `truncate`). The suite looks in Git's `usr\bin` itself, so don't put it on
  PATH: it would shadow Windows' `find.exe` and `sort.exe`.
- **MSYS2**: `xz`, `zstd`, and `mtools` (`pacman -S mingw-w64-x86_64-mtools`).
- **Python 3** with PyYAML.

Run once elevated **as well as** once normally. Some cases need
administrator; the refused-permission cases skip when elevated.

## Running part of the suite

```powershell
ctest --test-dir build-test -R rpiboot_thread_test       # one executable
build-test\test\rpiboot_thread_test.exe "[msd]"          # Catch2 tag
build-test\test\picker_models_test.exe "[cm]"
build-test\test\firmware_manager_test.exe "[msd]"
```

## The Compute Module tests

| Where | Tag / file | Covers |
|---|---|---|
| `src/test/rpiboot_thread_test.cpp` | `[msd]` | Finding a CM4/CM5 in boot mode, wrong board, no USB bus, step order, failure paths |
| `src/test/firmware_manager_test.cpp` | `[msd]` | Download pinned to a commit; SHA-256 helper; **pinned hashes match the bundled gadget** |
| `src/test/picker_models_test.cpp` | `[cm]` | Drive marking rules; CM4/CM5 → OS-list board matching (Pi 5 vs Pi 500) |
| `src/test/qml/tst_device_selection_step.qml` | | Board picker, boot-switch dialog, keyboard, coming back |
| `src/test/qml/tst_storage_selection.qml` | `test_cm_*` | Tag, wrong-drive confirmation, system drives still get the stricter dialog |
| `src/test/qml/tst_chaos_devices.qml` | | Random clicks and keys on the board picker while hostile board lists reload |
| `src/test/qml/tst_wizard_navigation.qml`, `tst_os_list_arrival.qml` | | Board step present online and offline |

```mermaid
flowchart TD
    subgraph Automated["Automated (ctest)"]
        U["C++ unit tests<br/>rpiboot_thread, firmware_manager,<br/>picker_models"]
        Q["QML tests<br/>device step, storage step,<br/>navigation, chaos storms"]
    end
    subgraph Manual["Manual (before release)"]
        H["Hardware checklist<br/>CM4 + CM5 + extra USB stick"]
    end
    U --> R{"All pass?"}
    Q --> R
    R -- yes --> H
    H --> OK["Release"]
    F1["Fake USB bus<br/>(makeUsbContext)"] -.-> U
    F2["Fake firmware<br/>(makeFirmwareManager)"] -.-> U
    F3["DriveListModel fed<br/>DeviceDescriptor lists"] -.-> U
```

The USB bus and firmware are replaced by fakes (`makeUsbContext()` /
`makeFirmwareManager()` overrides), so no board is needed.

## QML tests

All QML files run in one `qml_ui_test` process and **share one ImageWriter**.
That has consequences:

- Anything a test sets on `ImageWriterSingleton` is still there for the next
  file. Tests that pick a board must call
  `ImageWriterSingleton.cancelComputeModuleBoot(true)` in `cleanup()`.
  Otherwise the storage tests start in the CM flow and raise the
  wrong-drive dialog.
- Whether an OS list was fetched depends on earlier files. Cases needing one
  state `skip()` with a reason. `qml_ui_test_device_selection_offline` runs
  `tst_device_selection_step.qml` on its own to cover the no-list state.
- The `tst_chaos_*` storms use a fixed pair of seeds. Replay one with
  `RPI_CHAOS_SEED=<n>`. They must never reach a drive or confirm anything
  destructive: `tst_chaos_devices` treats the boot-switch **Continue** as
  off-limits, because it starts a real USB wait.

Run one QML file:

```powershell
build-test\test\qml_ui_test.exe -platform offscreen -input src\test\qml\tst_storage_selection.qml
```

## On real hardware (before every release)

The automated suite can't see the board. Check these by hand on a CM4 and a
CM5, on a Windows machine with **another USB stick connected**:

1. With the boot switch at 1: banner goes waiting → booting → ready, and one
   drive appears tagged **Compute Module**.
2. Choosing the USB stick raises the confirmation; cancel leaves nothing
   chosen.
3. Write and verify succeed; the Done step shows the switch-back reminder.
4. Switch at 0, power-cycle: the OS boots.
5. **Write another** with a second board: tag moves to the new board's drive.
6. Wrong board (CM4 connected, CM5 chosen): "different Raspberry Pi model".
7. On a machine without the driver: offer to install, then **Retry** works.
8. Rename `<app>\usbboot` away: the download fallback works (needs network).

## Other harnesses inherited from upstream

Linux-only and not part of the ordinary run. See the scripts in each folder:

- `src/test/fuzz/`: libFuzzer harnesses. Configure a separate tree, build
  the `fuzzers` target, seed with `make_seeds.py`, run `run_fuzzers.sh`.
- `src/test/screenshots/`: UI screenshots (`-DENABLE_TEST_HOOKS=ON`,
  `screenshots_desktop` target).
- `src/test/embedded_scaling/`: display-scaling matrix for the embedded build.
- `src/test/wifi_sim/`: simulated Wi-Fi access points (needs root,
  hostapd, NetworkManager).
- Real-libusb tests (`rpiboot_usb_device_test`) use an emulated USB gadget
  through usbip; run as root on Linux with `usbip` installed.
