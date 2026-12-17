---
name: run-tests
description: Configure, build and run Cytron CM Imager's test suite (Catch2 C++ tests and QtQuickTest QML tests), all of it or just the Compute Module cases, and read the results. Use when asked to test, verify a change, or check whether the suite passes.
---

# Run the test suite

Reference: `doc/testing.md`.

## Steps

1. **Use a separate build folder** (`build-test`), never `build\`, which
   `build-windows.ps1` configures without tests:
   ```powershell
   $t = "$env:USERPROFILE\cm-toolchain"
   $env:PATH = "$t\venv\Scripts;$t\Qt\Tools\mingw1510_64\bin;$t\Qt\6.12.1\mingw_64\bin;$t\git\cmd;$env:PATH"
   cmake -S src -B build-test -G Ninja -DCMAKE_BUILD_TYPE=Debug `
     "-DQt6_ROOT=$t\Qt\6.12.1\mingw_64" "-DMINGW64_ROOT=$t\Qt\Tools\mingw1510_64" `
     -DBUILD_TESTING=ON -DENABLE_TELEMETRY=OFF -DIMAGER_SIGNED_APP=OFF
   cmake --build build-test --parallel $env:NUMBER_OF_PROCESSORS
   ```
   `cmake`/`ninja` live in `venv\Scripts`, so it must be on PATH. Keep
   `build-test` between runs: a cold configure takes ~8 min and a cold build
   20-40 min; incremental builds are fast.
   If the build fails with `protoc.exe` exit code 3221225477 (0xC0000005),
   the Debug protoc crashes on MinGW. Copy a working one over it, then
   rebuild: `Copy-Item build\_deps\protobuf-build\protoc.exe
   build-test\_deps\protobuf-build\protoc.exe -Force` (needs the PATH above
   to run).

2. **Pick the scope:**
   - Whole suite: `ctest --test-dir build-test -j $env:NUMBER_OF_PROCESSORS --output-on-failure`
   - Compute Module C++ cases:
     ```powershell
     build-test\test\rpiboot_thread_test.exe "[msd]"
     build-test\test\firmware_manager_test.exe "[msd]"
     build-test\test\picker_models_test.exe "[cm]"
     ```
   - One QML file:
     `build-test\test\qml_ui_test.exe -platform offscreen -input src\test\qml\<file>.qml`
   - After changing the wizard QML, run at least `tst_device_selection_step`,
     `tst_storage_selection`, `tst_chaos_devices`, `tst_wizard_navigation`,
     `tst_os_list_arrival`, then the whole `qml_ui_test`.

3. **Report** passes, failures (with output), and skips with their reasons.
   Many skips are expected: missing fixture tools (MSYS2 `xz`/`zstd`/`mtools`,
   PyYAML), no elevation, no OS list fetched. Don't count a skip as a pass.

## Gotchas

- QML files share one `ImageWriterSingleton`. A test that selects a board
  must call `ImageWriterSingleton.cancelComputeModuleBoot(true)` in
  `cleanup()`. If storage tests unexpectedly open the
  "This may not be the Compute Module" dialog, a test before them leaked a
  board.
- A chaos failure prints its seed; replay with `$env:RPI_CHAOS_SEED=<n>`.
- If `firmware_manager_test` fails *"The pinned hashes match the gadget
  bundled with the app"*, the gadget files and the pin in
  `src/rpiboot/firmware_manager.h` disagree. Use the `update-usbboot-gadget`
  skill; don't edit the test.
- Tests never need a real board. If one seems to, it's missing a
  `makeUsbContext()` / `makeFirmwareManager()` fake.
- Hardware behaviour can only be checked by a person: give the user the
  "On real hardware" checklist from `doc/testing.md` rather than claiming it
  was verified.
