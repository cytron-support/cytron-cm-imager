# Cytron CM Imager

Flash an operating system onto the eMMC or NVMe of a Raspberry Pi
**Compute Module 4** or **Compute Module 5** that sits on a carrier board
connected to your computer over USB. You don't need to run `rpiboot`
separately.

Cytron CM Imager is based on [Raspberry Pi Imager](https://github.com/raspberrypi/rpi-imager),
with usbboot's mass-storage gadget built in. Version: see
[src/cytron-version.txt](src/cytron-version.txt).

## Quick start

1. Install from the Windows installer (`cytron-cm-imager_<version>.exe`).
2. Open the app and choose **Compute Module 4** or **Compute Module 5**.
3. Set the carrier board's boot switch to **1**, connect the board's USB port
   to this computer, and power it on.
4. Choose an OS, then choose the drive tagged **Compute Module**.
5. Write. When it has finished, power the board off, set the switch back to
   **0** and power it on.

The full steps and troubleshooting are in the [user guide](doc/user-guide.md).

## Documentation

| For | Read |
|---|---|
| People flashing boards | [doc/user-guide.md](doc/user-guide.md) |
| How the Compute Module flow works, and what differs from upstream | [doc/architecture.md](doc/architecture.md) |
| Building the app and the installer | [doc/building.md](doc/building.md) |
| Running the tests | [doc/testing.md](doc/testing.md) |
| Releasing, updating the gadget, syncing with upstream | [doc/maintenance.md](doc/maintenance.md) |

Claude Code skills for these tasks are in [.claude/skills/](.claude/skills/).

## Repository layout

```
build-windows.ps1        Windows build entry point (app + installer)
src/                     The application: C++ and QML
  rpiboot/               USB boot protocol and firmware handling (CM flow)
  wizard/                The wizard's steps and dialogs (QML)
  usbboot/               Bundled usbboot mass-storage gadget, installed with the app
  windows/  linux/  mac/ Platform code and packaging
  test/                  C++ and QML test suite
  dependencies/          CMake recipes for third-party libraries
  icons/  fonts/         Bundled assets (icons/source/ = logo artwork, not bundled)
doc/                     Documentation (and the Linux man page)
tools/
  os-list/               OS list JSON schema, example, and create_local_json.py
  performance/           analyse_performance.py for exported performance reports
.claude/skills/          Claude Code skills for building, testing, releasing
.github/                 Issue templates
debian/  qt/  create-*.sh  Makefile
                         Upstream Linux/macOS/embedded packaging. Not used for
                         Windows releases; kept so upstream merges stay clean.
```

## Licence

Apache-2.0, as upstream. See [license.txt](license.txt). The bundled usbboot
files in [src/usbboot/](src/usbboot/) keep their own licences.

Raspberry Pi is a trademark of Raspberry Pi Ltd. This app is not made or
endorsed by Raspberry Pi Ltd.
