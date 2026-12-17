---
name: diagnose-cm-flash
description: Diagnose a Compute Module that Cytron CM Imager won't detect, boot or write, from a user report, screenshot or log file, and trace a message back to the code. Use for support questions, bug reports, or "why does it say …" about the CM4/CM5 flashing flow.
---

# Diagnose a Compute Module flashing problem

References: `doc/user-guide.md` (Troubleshooting), `doc/architecture.md`
(the flow and its states).

## 1. Place the failure in the flow

| Banner state / message | Stage | Code |
|---|---|---|
| "waiting for USB boot", never changes | Board not seen on USB | `RpibootThread::waitForBootDeviceArrival` (`src/rpibootthread.cpp`) |
| "A different Raspberry Pi model is connected…" | Boot-mode device with the other chip's PID (0x2711 CM4, 0x2712 CM5) | same |
| "The Raspberry Pi USB boot driver is not installed" | WinUSB missing (6 consecutive polls) | `reportDriverMissing`, `PlatformQuirks::isUsbDeviceWithoutDriver` |
| "No Compute Module … was detected" | 5-minute arrival timeout | same |
| "Failed to obtain rpiboot firmware: …" | Gadget missing and download failed or failed its hash | `FirmwareManager::ensureMassStorageAvailable` (`src/rpiboot/firmware_manager.cpp`) |
| "rpiboot protocol failed" / "USB error" / "Timed out waiting for device to re-enumerate" | Sideload | `RpibootThread::runPhase`, `src/rpiboot/` |
| "ready" but no drive appears | Gadget booted; the OS didn't list a disk | Drive list (`src/drivelistmodel.cpp`), the board's storage |
| Drive appears but has no **Compute Module** tag | It isn't USB, or was present before the board was chosen | `processDriveList` marking rule |
| Write fails | Upstream write path or writer helper | `downloadthread.cpp`, `%TEMP%\cytron-cm-imager-helper.log` |

To find the source of any message:
`git grep -n "<distinctive words>" -- src ':!src/dependencies' ':!*.ts'`.

## 2. Ask for what's missing

- Board (CM4/CM5, Lite or eMMC, NVMe?), carrier board model, boot switch
  position, cable type, direct port or hub.
- App version (window title) and Windows version.
- A log: `cytron-cm-imager.exe --log-file %TEMP%\cm-imager.log --debug`, plus
  `%TEMP%\cytron-cm-imager-helper.log` for write failures.

## 3. Read the log

Useful lines in a `--debug` log:
- `MSD: found Compute Module N at bus … addr … serial#`: the board was seen.
- `MSD: a boot-mode device is present but not a …`: wrong board.
- `FirmwareManager: using bundled mass-storage gadget from …` or `… downloading from usbboot`.
- `FirmwareManager: SHA-256 mismatch for …`: a bad download. The file was
  deleted; retrying downloads it again.
- `rpiboot: device serial# … → upload bootcode` / `→ skip to file server`.
- `Drive added: …` and `Drive marked as Compute Module storage: …`.

## 4. Answer

Give the user the most likely cause first, in plain words, with the one
thing to try. If it looks like a bug, name the file and function, say what
evidence points there, and offer to reproduce it with a test using the fakes
in `src/test/rpiboot_thread_test.cpp`. Don't guess about hardware you can't
see. Say what would confirm the cause.
