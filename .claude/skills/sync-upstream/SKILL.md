---
name: sync-upstream
description: Bring changes from upstream Raspberry Pi Imager (github.com/raspberrypi/rpi-imager) into Cytron CM Imager without losing the Compute Module flow or the Cytron identity. Use when asked to merge, rebase onto, update from, or compare with upstream rpi-imager.
---

# Sync with upstream Raspberry Pi Imager

Reference: `doc/maintenance.md` → "Taking changes from upstream" and
`doc/architecture.md` → "What differs from upstream".

## First time only: find the fork point

The first commit (`Baseline: Cytron CM Imager 1.0.0-beta as found`) has no
upstream history. Before merging anything:

1. `git remote add upstream https://github.com/raspberrypi/rpi-imager.git` and
   `git fetch upstream --tags`.
2. Find the upstream tag closest to the baseline. For a few candidate tags,
   compare files the fork never touched (for example
   `src/devicewrapper.cpp`, `src/privileged_io/`, `src/test/`) with
   `git diff <tag> <baseline> --stat -- <paths>`. The tag with the smallest
   diff is the fork point.
3. Record it in `doc/maintenance.md` and confirm with the user.
4. To make later merges three-way, create a branch from that tag, apply the
   baseline tree to it as one commit, and merge that into `main` with
   `-s ours`. Do this only with the user's approval.

## Each sync

1. Branch: `git switch -c sync/upstream-<tag>`.
2. `git merge <upstream-tag>`.
3. Resolve conflicts:
   - **Keep Cytron's side** for every file in the "What differs from
     upstream" table, then re-apply any upstream bug fixes in those files by
     hand.
   - **Keep the identity**: `cytron-cm-imager.exe`, "Cytron Technologies"
     (publisher and signer), `CytronCMImagerMutex`, "Cytron CM Imager" in
     user-facing strings, the installer `AppId`, `ENABLE_TELEMETRY` /
     `ENABLE_CHECK_VERSION` defaulting to OFF, and no update prompt in
     `OSSelectionStep.qml`.
   - Take upstream's side everywhere else.
4. Search for upstream strings that came back:
   `git grep -n "Raspberry Pi Imager" -- src ':!src/test' ':!src/dependencies' ':!*.ts'`.
   Rebrand any that users see.
5. Read upstream's changes to `src/rpiboot/`, `src/rpibootthread.*`,
   `src/drivelistmodel.*`, `src/hwlistmodel.*` and the wizard steps
   (`DeviceSelectionStep`, `StorageSelectionStep`, `WizardContainer`,
   `DoneStep`). The CM flow is built on them, so a clean merge can still
   break it.
6. Use the `run-tests` skill for the whole suite, then give the user the
   hardware checklist.
7. Summarise for the user: the upstream tag, notable upstream changes,
   conflicts and how each was resolved, and test results. Don't merge the
   branch into `main` without approval.
