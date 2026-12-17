/*
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (C) 2025 Raspberry Pi Ltd
 *
 * Downloads and caches rpiboot firmware (fastboot gadget, bootcode
 * binaries, secure-boot-recovery, etc.) from GitHub raw URLs.
 *
 * Files are fetched individually from the master/main branches of
 * the usbboot and rpi-sb-provisioner repositories and cached
 * locally under a single "master/" directory.
 */

#ifndef RPIBOOT_FIRMWARE_MANAGER_H
#define RPIBOOT_FIRMWARE_MANAGER_H

#include "rpiboot_types.h"

#include <atomic>
#include <filesystem>
#include <istream>
#include <optional>
#include <string>
#include <vector>

namespace rpiboot {

class FirmwareManager {
public:
    FirmwareManager();
    virtual ~FirmwareManager() = default;

    // Ensure that firmware for the given mode and chip generation is
    // available in the local cache.  Downloads on first use; subsequent
    // calls return the cached path.
    // Returns the path to the firmware directory, or empty on failure.
    // Virtual for the same reason cacheRoot() is: RpibootThread's sequence
    // begins here, and a test that cannot get past the download cannot
    // reach any of it.
    virtual std::filesystem::path ensureAvailable(SideloadMode mode,
                                           ChipGeneration chip,
                                           ProgressCallback progress,
                                           std::atomic<bool>& cancelled);

    // Return the cache root (platform-appropriate app data directory).
    // Virtual so a test can point an instance somewhere disposable rather
    // than at the developer's real cache -- see usbbootBase() and friends.
    virtual std::filesystem::path cacheRoot() const;

    // Set a local fastboot gadget image (boot.img) to use instead of
    // downloading from GitHub.  When non-empty, ensureAvailable() copies
    // this file into the cache as fastboot/boot.img, bypassing the
    // remote download for that entry.
    void setCustomFastbootGadget(const std::string& path) { _customFastbootGadget = path; }
    const std::string& customFastbootGadget() const { return _customFastbootGadget; }

    // When non-empty, sign the fastboot gadget (boot.img) with this RSA-2048
    // private key (PEM) to produce fastboot/boot.sig.  Required when
    // re-provisioning a CM5 whose secure-boot OTP is fused — the bootloader
    // refuses to load an unsigned gadget.
    void setSignFastbootGadgetKey(const std::string& keyPath) { _signFastbootGadgetKey = keyPath; }
    const std::string& signFastbootGadgetKey() const { return _signFastbootGadgetKey; }

    // Clear all cached firmware
    void clearCache();

    // Virtual alongside ensureAvailable(): the pair is what a caller reports
    // to the user when firmware cannot be had, so a stand-in has to be able
    // to supply both.
    virtual const std::string& lastError() const { return _lastError; }

    // usbboot hosts the rpiboot USB-protocol scaffolding — gadget kernels
    // (fastboot-gadget.img, mass-storage-gadget64), the fastboot bootfiles
    // bundle (firmware/bootfiles.bin), the BCM2836/7 MSD-mode bootcode
    // (msd/bootcode.bin), and the secure-boot-recovery text configs
    // (boot.conf, config.txt).  Anything resembling actual EEPROM payload
    // or recovery firmware under usbboot is a git-symlink into rpi-eeprom
    // — and GitHub raw HTTP serves symlinks as ~30 bytes of target-path
    // text, not the binary.  Don't fetch those paths via this base; go to
    // EEPROM_RAW_BASE instead.
    static constexpr const char* USBBOOT_RAW_BASE =
        "https://github.com/raspberrypi/usbboot/raw/refs/heads/master/";
    // rpi-eeprom is the canonical source for the BCM2711/BCM2712 bootloader
    // firmware shipped to end users: pieeprom-DATE.bin (the signed EEPROM
    // image) and recovery.bin (the unsigned recovery binary that doubles as
    // the USB-mode bootcode we upload via rpiboot during SBR).  Both live
    // under firmware-271X/{channel}/; we pull from `latest`.  pieeprom
    // filenames are dated, so the latest version must be resolved at
    // runtime via firmware-271X/versions.txt — see
    // resolveLatestEepromVersion().  recovery.bin is a stable filename.
    static constexpr const char* EEPROM_RAW_BASE =
        "https://github.com/raspberrypi/rpi-eeprom/raw/refs/heads/master/";
    // rpi-sb-provisioner's host-support/ directory is where the fastboot
    // gadgets live.  It ships one per device family — fastboot-gadget-pi4-family.img,
    // fastboot-gadget-pi5-family.img and the self-contained
    // fastboot-gadget.2710-bootfiles-bin — plus an all-devices
    // fastboot-gadget.img kept only for a station that cannot identify what it
    // has connected.  We fetch the family image for the PID we enumerated on;
    // see fastbootGadgetFamilySlug().
    static constexpr const char* PROVISIONER_RAW_BASE =
        "https://github.com/raspberrypi/rpi-sb-provisioner/raw/refs/heads/main/";
    // Cytron: the mass-storage gadget download (used only when the bundled
    // copy in <app>/usbboot is missing) is pinned to the usbboot commit the
    // bundled files were taken from, and every file is checked against the
    // SHA-256 of the bundled copy.  The gadget runs as root on the module, so
    // an unpinned fetch from master would run whatever master holds today.
    // To update the gadget: replace src/usbboot/mass-storage-gadget64/*,
    // then update this commit and the hashes below together.
    static constexpr const char* USBBOOT_MSD_PINNED_BASE =
        "https://github.com/raspberrypi/usbboot/raw/c0b45559946699df7fc9af747af5c6e674b9794b/";
    static constexpr const char* MSD_BOOT_IMG_SHA256 =
        "e68d4614a0cbdb8404670e350b2ab261f4233dfba5e05e6d7dd691fd33bf254f";
    static constexpr const char* MSD_BOOTFILES_SHA256 =
        "77bb80cbd6b11909c32cf8ca7d890a02052c6681e01e3380dbc48997429c3b06";
    static constexpr const char* MSD_CONFIG_TXT_SHA256 =
        "f74a9db07cd32f418e25754134840b138486e39cda2a4e536042b86c5c67b687";

    // Where the firmware comes from, as overridable accessors rather than
    // the constants directly.
    //
    // ensureAvailable() is the largest untested thing in this class, and the
    // only reason is that these are compile-time constants pointing at
    // github.com: nothing short of real network access could reach it.
    // Reading them through virtuals lets a test point the whole download and
    // cache path at a local server. Production behaviour is unchanged --
    // these return exactly the constants above.
protected:
    virtual std::string usbbootBase() const { return USBBOOT_RAW_BASE; }
    virtual std::string eepromBase() const { return EEPROM_RAW_BASE; }
    virtual std::string provisionerBase() const { return PROVISIONER_RAW_BASE; }
    virtual std::string massStorageBase() const { return USBBOOT_MSD_PINNED_BASE; }
    // Expected lowercase hex SHA-256 of a downloaded mass-storage gadget file
    // (keyed by its name in mass-storage-gadget64/), or empty to skip the
    // check.  Virtual so a test serving its own fixtures can supply theirs.
    virtual std::string expectedMassStorageSha256(const std::string &name) const;
public:
    // Lowercase hex SHA-256 of a file, or empty if it cannot be read.
    static std::string sha256OfFile(const std::filesystem::path &path);
protected:


// Protected rather than private so a test can subclass and drive the cache
// logic directly.
//
// buildManifest(), findCachedVersion(), validateCacheForDevice() and
// clearCache()'s helpers are pure filesystem work -- they decide which
// firmware files are needed, whether what is already on disk can be trusted
// for a given board, and what to throw away. That is worth testing on its
// own, but the only public way in is ensureAvailable(), which downloads from
// the network first. Widening the access from private to protected changes
// nothing for existing callers and keeps the class's public surface exactly
// as it was.
protected:
    struct ManifestEntry {
        std::string url;
        std::string localPath;  // relative to the version dir
    };

    // Build the list of files to download for a given mode + chip.
    // For SecureBootRecovery, eepromVersion identifies the dated pieeprom
    // bin in rpi-eeprom (e.g. "2026-05-22" → pieeprom-2026-05-22.bin).
    // When std::nullopt, the EEPROM/recovery URLs fall back to whatever's
    // in the local cache (offline mode); the cache check upstream will
    // refuse to proceed if those files aren't actually there.
    std::vector<ManifestEntry> buildManifest(SideloadMode mode,
                                              ChipGeneration chip,
                                              const std::optional<std::string>& eepromVersion = std::nullopt) const;

    // Fetch rpi-eeprom's firmware-271X/versions.txt and return the first
    // (newest) version it lists.  Returns std::nullopt on network failure;
    // caller falls back to the cached version sidecar.
    // Choose the version to use from the body of rpi-eeprom's versions.txt.
    // Split out from the fetch so it can be tested against hand-written
    // files: the choice matters because an archived ("old") row is not
    // guaranteed to exist under the latest/ channel we download from, so
    // selecting one yields a URL that 404s and the device gets no firmware.
    static std::optional<std::string> selectLatestVersion(std::istream& in,
                                                          const std::string& firmwareDir);

    std::optional<std::string> resolveLatestEepromVersion(ChipGeneration chip,
                                                           std::atomic<bool>& cancelled);

    // Download a single file via curl
    bool downloadFile(const std::string& url,
                       const std::filesystem::path& destPath,
                       ProgressCallback progress,
                       std::atomic<bool>& cancelled);

    // Check that a cached version directory contains the required files
    // for the given chip generation and sideload mode.
    bool validateCacheForDevice(const std::filesystem::path& versionDir,
                                 SideloadMode mode,
                                 ChipGeneration chip) const;

    // Check whether <cacheRoot>/master/ validates for the given mode + chip.
    std::optional<std::filesystem::path> findCachedVersion(SideloadMode mode,
                                                            ChipGeneration chip) const;

    // Extract bootcode from the fastboot bootfiles.bin TAR archive.
    // BCM2711 → bootcode4.bin, BCM2712 → bootcode5.bin.
    bool extractBootcodeFromBootfiles(const std::filesystem::path& versionDir,
                                       ChipGeneration chip,
                                       const std::string& subdir = "fastboot");

    // SideloadMode::MassStorage: stage usbboot's mass-storage-gadget64
    // (boot.img + config.txt + bootfiles.bin) under
    // <versionDir>/mass-storage-gadget64 and extract the second-stage
    // bootcode.  Prefers the copy bundled next to the executable (see
    // bundledMassStorageGadgetDir()), falling back to downloading the same
    // files from the usbboot repository.
    std::filesystem::path ensureMassStorageAvailable(ChipGeneration chip,
                                                     ProgressCallback progress,
                                                     std::atomic<bool>& cancelled);

public:
    // Where the application ships usbboot's mass-storage-gadget64 files.
    // Empty if the files are not bundled with this build.
    static std::filesystem::path bundledMassStorageGadgetDir();

protected:

    // Make the SecureBootRecovery config.txt re-enumerate the device back
    // into rpiboot after writing the EEPROM, so we can scan for completion.
    // Strips any existing set_boot_order= / recovery_reboot= lines from the
    // upstream config and appends our required pair (set_boot_order=0x3
    // *before* recovery_reboot=1 — order is load-bearing per the bootloader's
    // section processing).  Idempotent; no-op if the file doesn't exist.
    bool ensureSbrReenumerates(const std::filesystem::path& versionDir,
                                ChipGeneration chip);

    std::string _lastError;
    std::string _customFastbootGadget;
    std::string _signFastbootGadgetKey;
};

} // namespace rpiboot

#endif // RPIBOOT_FIRMWARE_MANAGER_H
