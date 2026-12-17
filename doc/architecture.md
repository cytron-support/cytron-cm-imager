# Architecture

Cytron CM Imager is Raspberry Pi Imager (Qt 6, C++ and QML) with one new
flow. When the user picks a Compute Module, the app boots that board over
USB into usbboot's **mass-storage gadget**: a small Linux system that exposes
the module's eMMC/NVMe to the host as an ordinary USB disk. From then on,
the normal Raspberry Pi Imager write path does the rest.

Everything else (download, decompression, customisation, the privileged
writer helper, verification) is inherited unchanged.

## The Compute Module flow

```mermaid
flowchart TD
    A["DeviceSelectionStep<br/>user picks CM4 / CM5"] --> B{"Boot-switch dialog<br/>box ticked?"}
    B -- Cancel --> A
    B -- Continue --> C["ImageWriter::startComputeModuleBoot(board)"]
    C --> D["DriveListModel::beginComputeModuleWatch()<br/>baseline = drives present now"]
    C --> E["RpibootThread<br/>SideloadMode::MassStorage"]
    E --> F["waitForBootDeviceArrival()<br/>poll libusb for PID 0x2711 / 0x2712"]
    F --> G["FirmwareManager::ensureMassStorageAvailable()"]
    G --> G1{"Bundled gadget<br/>in &lt;app&gt;/usbboot?"}
    G1 -- yes --> H["Stage bundled files"]
    G1 -- no --> G2["Download from pinned usbboot commit<br/>check SHA-256"]
    G2 --> H
    H --> I["runPhase(): upload bootcode,<br/>serve boot.img, config.txt, bootfiles.bin"]
    I --> J["emit massStorageReady()"]
    J --> K["Board re-enumerates as a USB disk"]
    K --> L["Drive list poll:<br/>new USB drive marked isComputeModule"]
    D -.-> L
    L --> M["StorageSelectionStep<br/>'Compute Module' tag"]
    M --> N{"User picks the<br/>tagged drive?"}
    N -- yes --> O["Write + verify<br/>(upstream code)"]
    N -- no --> P["ConfirmNonComputeModuleDriveDialog"]
    P -- confirmed --> O
    P -- cancelled --> M
    O --> Q["DoneStep<br/>'flip the boot switch back to 0'"]
```

### Who talks to whom during the boot

```mermaid
sequenceDiagram
    participant UI as QML wizard
    participant IW as ImageWriter
    participant DL as DriveListModel
    participant RT as RpibootThread
    participant FM as FirmwareManager
    participant CM as Compute Module (USB)

    UI->>IW: startComputeModuleBoot("cm5")
    IW->>DL: beginComputeModuleWatch()
    IW->>RT: start()
    IW-->>UI: state "waiting"
    loop every 500 ms, up to 5 min
        RT->>CM: scan for Broadcom boot device (PID 0x2712)
    end
    RT-->>IW: bootDeviceFound
    IW-->>UI: state "booting"
    RT->>FM: ensureMassStorageAvailable(BCM2712)
    FM-->>RT: firmware dir
    RT->>CM: bootcode, then boot.img / config.txt / bootfiles.bin
    CM-->>CM: Linux gadget starts, leaves the bus
    RT-->>IW: massStorageReady
    IW-->>UI: state "ready"
    CM->>DL: appears as USB mass-storage disk
    DL-->>UI: new row, isComputeModule = true
```

### States shown to the user

`ImageWriter` exposes `computeModuleBootState()`. StorageSelectionStep's
banner shows it and updates on the `computeModuleBootChanged(state, message)`
signal.

```mermaid
stateDiagram-v2
    [*] --> idle
    idle --> waiting: board confirmed
    waiting --> booting: boot-mode device found
    waiting --> error: timeout / no driver / USB bus unavailable
    booting --> ready: gadget handed over
    booting --> error: sideload failed
    ready --> waiting: Detect again / Write another
    error --> waiting: Retry
    waiting --> idle: start over
    booting --> idle: start over
    ready --> idle: start over
    error --> idle: start over
```

| State | Meaning |
|---|---|
| `idle` | No board chosen, or the boot was cancelled |
| `waiting` | Polling USB for a boot-mode device of the chosen chip (up to 5 minutes) |
| `booting` | Device found; gadget being sideloaded |
| `ready` | Gadget handed over; the disk should appear within ~30 s |
| `error` | Message says why (no driver, wrong board, timeout, USB failure) |

**Retry** and **Detect again** call `startComputeModuleBoot(board, true)`.
Going back to the board step and re-confirming the same board keeps the run
that is already in progress. Choosing a different board restarts it.
**Write another** restarts it for the next board. Starting over
(`resetWizard`) calls `cancelComputeModuleBoot(true)`, which forgets the
board and clears all drive marks.

### Recognising the module's drive

The mass-storage gadget gives no reliable identity the drive list can see,
so recognition is by timing (`src/drivelistmodel.cpp`):

- `beginComputeModuleWatch()` records the device paths present now. Drives
  already marked keep their mark.
- Each USB, non-system drive that appears afterwards, and is not in that
  baseline, is marked. QML reads the mark as the `isComputeModule` role
  (0x10E).
- A removed drive loses its mark. Paths that come back count as new.
- `endComputeModuleWatch()` clears everything.

```mermaid
flowchart TD
    A["Drive appears in a poll"] --> B{"Watch active?<br/>(board chosen)"}
    B -- no --> X["Not marked"]
    B -- yes --> C{"USB?"}
    C -- no --> X
    C -- yes --> D{"System drive?"}
    D -- yes --> X
    D -- no --> E{"rpiboot / fastboot<br/>device?"}
    E -- yes --> X
    E -- no --> F{"In the baseline<br/>taken at board choice?"}
    F -- yes --> X
    F -- no --> M["Marked: tagged 'Compute Module'"]
    M --> R["Removed from the bus"] --> U["Mark dropped"]
```

Wrongly marking a drive is the dangerous mistake, so the rule is strict:
USB only, never system drives. Wrongly leaving the module's drive unmarked
costs the user one confirmation.

### The gadget files

`src/usbboot/mass-storage-gadget64/` holds `boot.img`, `config.txt` and
`bootfiles.bin` from usbboot commit `c0b4555`. They're installed beside the
executable (`<app>/usbboot/`). `FirmwareManager::bundledMassStorageGadgetDir()`
looks there, then in the macOS and Linux equivalents. If they're missing, the
same files are downloaded from that commit and each SHA-256 is checked
(`USBBOOT_MSD_PINNED_BASE`, `MSD_*_SHA256` in
`src/rpiboot/firmware_manager.h`). Either way they're staged into the
firmware cache before serving.

### Windows driver

In boot mode the board needs the WinUSB driver. The installer runs
`pnputil /add-driver rpiboot-winusb.inf /install`. When the driver is
missing (`PlatformQuirks::isUsbDeviceWithoutDriver` holds for 6 consecutive
polls), the thread emits `usbDriverMissing`, and `main.qml` offers to install
the bundled driver.

## What differs from upstream

| Area | Files |
|---|---|
| `SideloadMode::MassStorage` | `src/rpiboot/rpiboot_types.h` |
| Gadget staging: bundled copy, or pinned and hash-checked download | `src/rpiboot/firmware_manager.{h,cpp}` |
| Serve from `mass-storage-gadget64/`; no next-stage confirmation | `src/rpiboot/rpiboot_protocol.cpp` |
| Wait for a CM4/CM5 in boot mode, then sideload | `src/rpibootthread.{h,cpp}` |
| `startComputeModuleBoot` / `cancelComputeModuleBoot` / state signal | `src/imagewriter.{h,cpp}` |
| Drive marking (`isComputeModule` role) | `src/drivelistmodel.{h,cpp}` |
| CM4/CM5 → OS-list board (`indexForComputeModule`) | `src/hwlistmodel.{h,cpp}` |
| Board picker, boot-switch dialog | `src/wizard/DeviceSelectionStep.qml`, `src/wizard/dialogs/BootSwitchConfirmDialog.qml` |
| Board step always shown; sidebar label "Board" | `src/wizard/WizardContainer.qml` |
| Status banner, drive tag, wrong-drive confirmation | `src/wizard/StorageSelectionStep.qml`, `src/wizard/dialogs/ConfirmNonComputeModuleDriveDialog.qml` |
| Switch-back reminder | `src/wizard/DoneStep.qml` |
| No update prompt (the feed advertises Raspberry Pi Imager) | `src/wizard/OSSelectionStep.qml` |
| Telemetry and update check off by default | `src/CMakeLists.txt` |
| Identity: name, exe `cytron-cm-imager.exe`, publisher/signer "Cytron Technologies", mutex, version file | `src/cmake/rpi_imager_identity.cmake`, `src/cmake/GenerateVersion.cmake`, `src/cytron-version.txt`, `src/main.cpp`, `src/cli.cpp`, `src/windows/*` |
| Bundle `src/usbboot/` and the WinUSB driver | `src/CMakeLists.txt`, `src/windows/rpi-imager.iss.in` |

Internal names (`rpi-imager-writer.exe`, `rpi-imager-callback-relay.exe`, the
`RpiImager` QML module, CMake target names) are unchanged, to keep upstream
merges simple.

## Known limits

- One board at a time. With two boards of the same chip in boot mode, the
  first one found is used.
- Drive recognition is by timing, not by USB identity.
- The fastboot and secure-boot-recovery paths inherited from upstream still
  download from usbboot/rpi-eeprom `master` without pinning. The CM flow
  doesn't use them.
- The OS list, its board list and the OS images come from Raspberry Pi's
  servers (`OSLIST_URL` in `src/config.h`).
