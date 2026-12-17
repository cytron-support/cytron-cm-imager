---
name: build-windows
description: Build Cytron CM Imager on Windows, with or without the Inno Setup installer, and fix configure and build failures. Use when asked to build, compile, package, or produce an installer or exe for this repo.
---

# Build Cytron CM Imager on Windows

Reference: `doc/building.md`.

## Steps

1. **Check the toolchain** before building. Report anything missing and stop:
   ```powershell
   $t = "$env:USERPROFILE\cm-toolchain"
   Test-Path "$t\Qt\6.12.1\mingw_64", "$t\Qt\Tools\mingw1510_64", "$t\git\cmd", "$t\InnoSetup6\ISCC.exe", "$t\signtool.exe"
   Get-Command cmake, ninja
   ```
   If the user's toolchain is elsewhere, pass `-Toolchain <dir>`.

2. **Check `build\` belongs to this machine.** `build\CMakeCache.txt` records
   the source path it was configured for (`CMAKE_HOME_DIRECTORY`). If that's
   another machine's path, ask before deleting `build\`, because it may hold
   the only copy of an installer the user wants. With approval, delete it so
   the configure starts clean.

3. **Build.** Run in the background; a cold build takes a long time:
   ```powershell
   powershell -ExecutionPolicy Bypass -File build-windows.ps1              # app
   powershell -ExecutionPolicy Bypass -File build-windows.ps1 -Installer   # app + installer
   ```
   Keep `-Jobs` at 4 or below on 16 GB machines (Qt and protobuf compiles
   take ~1.5 GB each).

4. **Report outputs**: `build\deploy\cytron-cm-imager.exe`, and with
   `-Installer`, `build\installer\cytron-cm-imager_<version>.exe` plus its
   `.spdx.json` and `.cdx.json`.

## Common failures

| Symptom | Cause / fix |
|---|---|
| Configure fails cloning curl/libarchive/xz/… | `src/dependencies/vendor/` isn't checked in; CMake clones each library. Needs network and `git` on PATH (the script adds `cm-toolchain\git\cmd`). |
| `signtool` error, or no cert with thumbprint `CF0262D7…` | Not on the signing machine. For a local build, create a self-signed code-signing cert with `O=Cytron Technologies` in `CurrentUser\My` and add `-DIMAGER_SIGNING_CERT_SHA1=<thumbprint>` to the configure in the script, or tell the user this machine can't produce a release. |
| Installer step: missing `D3Dcompiler_47.dll` | The script copies it from System32; check that it exists there. |
| Inno Setup errors on syntax | Inno Setup 7 installed; needs 6.5+ 6.x. |
| Out of memory / compiler killed | Lower `-Jobs`. |
| Stale option values (telemetry, testing) | CMake cache keeps old values; reconfigure in a fresh `build\`. |

## Don't

- Don't set `ENABLE_TELEMETRY=ON` or `ENABLE_CHECK_VERSION=ON`. They point
  at Raspberry Pi's services.
- Don't change `RPI_IMAGER_WINDOWS_CLIENT_EXE`, `RPI_IMAGER_SIGNER_ORG` or
  the installer `AppId` to work around a build error. The writer helper's
  peer authentication and Windows upgrades depend on them.
- An unsigned build runs but **can't write to disks**: the writer helper
  refuses it. Say so if the user plans to test writing with it.
