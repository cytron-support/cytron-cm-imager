---
name: release
description: Prepare a Cytron CM Imager release (bump the version, run the tests, build and verify the signed Windows installer, tag) and produce the hardware checklist. Use when asked to release, ship, cut or publish a version, or bump the version number.
---

# Release Cytron CM Imager

Reference: `doc/maintenance.md` → "Releasing".

Publishing and tagging are outward-facing. Confirm the version number with
the user, and get approval before creating a tag or pushing.

## Steps

1. **Version.** Read `src/cytron-version.txt`. Agree the new version with
   the user. The leading `X.Y.Z` must be higher than the last release, or
   Windows upgrades may not replace the old install. Write it back as a
   single line.

2. **Working tree.** `git status` must be clean apart from the version bump.
   Report anything else and stop.

3. **Tests.** Use the `run-tests` skill for the whole suite. Any failure
   blocks the release. List the skips.

4. **Installer.** Use the `build-windows` skill with `-Installer`, starting
   from an empty `build\`. This must run on the machine with the Cytron
   code-signing certificate (thumbprint `CF0262D7…` in `build-windows.ps1`).
   Elsewhere, stop and say so.

5. **Verify the artefacts:**
   ```powershell
   $v = Get-Content src\cytron-version.txt
   signtool verify /pa /v "build\installer\cytron-cm-imager_$v.exe"
   signtool verify /pa build\deploy\cytron-cm-imager.exe
   signtool verify /pa build\deploy\rpi-imager-writer.exe
   Test-Path "build\installer\cytron-cm-imager_$v.exe.spdx.json", "build\installer\cytron-cm-imager_$v.exe.cdx.json"
   Test-Path build\deploy\usbboot\mass-storage-gadget64\boot.img, build\deploy\rpiboot-winusb.inf
   ```
   Both executables must be signed by the same certificate, or the writer
   helper refuses the app.

6. **Hardware sign-off.** Give the user the "On real hardware" checklist
   from `doc/testing.md` to run with this installer on a clean Windows
   machine. Don't tag until they confirm it passed.

7. **Commit and tag** (after approval):
   ```bash
   git commit -am "Release <version>"
   git tag v<version>
   ```
   Pushing and publishing the installer and SBOMs are the user's call.

## Report

Version, test results (pass/fail/skip counts), installer path and size,
signature results, and which steps are still open (hardware sign-off, push,
publish).
