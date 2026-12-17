---
name: update-usbboot-gadget
description: Update the bundled usbboot mass-storage-gadget64 files (boot.img, config.txt, bootfiles.bin) that boot a CM4/CM5 as a USB disk, and keep the pinned download commit and SHA-256 values in step. Use when asked to update, refresh or check the gadget, usbboot, or the CM boot firmware.
---

# Update the usbboot mass-storage gadget

Reference: `doc/maintenance.md` → "Updating the usbboot mass-storage gadget".

The three files in `src/usbboot/mass-storage-gadget64/` must come from one
usbboot commit. `src/rpiboot/firmware_manager.h` pins the download fallback
to that commit (`USBBOOT_MSD_PINNED_BASE`) and to their hashes
(`MSD_BOOT_IMG_SHA256`, `MSD_BOOTFILES_SHA256`, `MSD_CONFIG_TXT_SHA256`).

## Steps

1. **Pick the commit.** Default to the newest commit touching either file:
   ```bash
   curl -s "https://api.github.com/repos/raspberrypi/usbboot/commits?path=firmware/bootfiles.bin&per_page=1" | grep -m1 '"sha"'
   curl -s "https://api.github.com/repos/raspberrypi/usbboot/commits?path=mass-storage-gadget64/boot.img&per_page=1" | grep -m1 '"sha"'
   ```
   Use whichever is newer (check `"date"`), and confirm the other file is
   present at that commit. Tell the user which commit and date you chose.

2. **Download into a new empty scratch folder** (never straight into `src/`):
   ```bash
   C=<commit>; B=https://github.com/raspberrypi/usbboot/raw/$C
   curl -fL -o boot.img      $B/mass-storage-gadget64/boot.img
   curl -fL -o config.txt    $B/mass-storage-gadget64/config.txt
   curl -fL -o bootfiles.bin $B/firmware/bootfiles.bin
   ```
   `mass-storage-gadget64/bootfiles.bin` in the repo is a symlink: fetching
   it returns a few bytes of path text. Always take `firmware/bootfiles.bin`.
   Sanity check: `boot.img` is tens of MB, `bootfiles.bin` over 1 MB.

3. **Copy** the three files over `src/usbboot/mass-storage-gadget64/`.
   Leave `README.md` there as it is.

4. **Update the pin** in `src/rpiboot/firmware_manager.h`: the commit in
   `USBBOOT_MSD_PINNED_BASE` and the three hashes from
   `sha256sum src/usbboot/mass-storage-gadget64/{boot.img,bootfiles.bin,config.txt}`.
   Update the "Current pin" line in `doc/maintenance.md` and the commit
   in `doc/architecture.md`.

5. **Verify**: build and run `firmware_manager_test "[msd]"` (see the
   `run-tests` skill). The bundled-hash case must pass.

6. **Hand over** the hardware check: the user must flash a CM4 **and** a CM5
   with the new gadget before release. Say this hasn't been done.

## Checking the current pin without updating

Hash the bundled files and compare with the constants. To confirm the commit,
compare git blob hashes (`git hash-object <file>`) with
`https://api.github.com/repos/raspberrypi/usbboot/contents/<path>?ref=<commit>`
→ `"sha"`.
