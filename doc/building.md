# Building

Windows is the platform Cytron ships. Linux and macOS builds use upstream's
tooling, which is still in the tree but isn't exercised for this fork.

## Windows

### Toolchain

`build-windows.ps1` expects everything under `%USERPROFILE%\cm-toolchain`
(override with `-Toolchain <dir>`):

| Path under the toolchain | What |
|---|---|
| `Qt\6.12.1\mingw_64` | Qt 6.12.1, MinGW 64-bit |
| `Qt\Tools\mingw1510_64` | MinGW 15.1 (the compiler Qt was built with) |
| `venv\Scripts` | Python virtualenv, put on PATH for build scripts |
| `git\cmd` | Git (portable is fine); CMake clones the vendored libraries with it |
| `InnoSetup6\ISCC.exe` | Inno Setup **6.5 or later 6.x** (Inno Setup 7 isn't supported) |
| `signtool.exe` | From the Windows 10/11 SDK |

CMake and Ninja must also be on PATH.

The libraries under `src/dependencies/vendor/` (curl, libarchive, xz, zstd,
zlib, nghttp2, libusb) aren't checked in. Without them, CMake clones each one
at its pinned tag during configure, so the first configure needs network
access.

### Build

```mermaid
flowchart LR
    A["build-windows.ps1"] --> B["cmake configure<br/>(clones vendored libs<br/>on first run)"]
    B --> C["cmake --build"]
    C --> D["build/deploy/<br/>cytron-cm-imager.exe<br/>rpi-imager-writer.exe<br/>Qt DLLs, usbboot/, driver .inf"]
    D -- "-Installer" --> E["windeployqt + signtool<br/>+ Inno Setup"]
    E --> F["build/installer/<br/>cytron-cm-imager_ver.exe<br/>+ SBOMs"]
```

```powershell
powershell -ExecutionPolicy Bypass -File build-windows.ps1              # app only
powershell -ExecutionPolicy Bypass -File build-windows.ps1 -Installer   # app + installer
```

| Parameter | Default | Notes |
|---|---|---|
| `-Toolchain` | `%USERPROFILE%\cm-toolchain` | |
| `-BuildType` | `MinSizeRel` | Use `MinSizeRel` for anything you give to others |
| `-Jobs` | `4` | Protobuf and Qt compiles take ~1.5 GB each; keep it low on 16 GB machines |
| `-Installer` | off | Also builds the `inno_installer` target |

Output:

- `build\deploy\cytron-cm-imager.exe`, with `rpi-imager-writer.exe`,
  `rpi-imager-callback-relay.exe`, Qt DLLs, `rpiboot-winusb.inf` and
  `usbboot\`
- `build\installer\cytron-cm-imager_<version>.exe`, with `.spdx.json` and
  `.cdx.json` SBOMs

The script configures with telemetry off, testing off, the Windows helper
on, signing on, and the signer organisation "Cytron Technologies". To build
the tests, see [testing.md](testing.md).

`build\` is a CMake cache tied to one machine's paths. If you move the tree
or the toolchain, delete `build\` and configure again.

### Code signing, and why unsigned builds can't write

Writing to disks goes through `rpi-imager-writer.exe`, which runs elevated.
Before it accepts any request, it checks the program talking to it:

1. it's named `cytron-cm-imager.exe` (`RPI_IMAGER_WINDOWS_CLIENT_EXE`),
2. it sits beside `rpi-imager-writer.exe`, and
3. it's Authenticode-signed by a certificate whose organisation (O=) is
   `RPI_IMAGER_SIGNER_ORG` ("Cytron Technologies") and whose SHA-1
   thumbprint is on the allowlist built at configure time.

```mermaid
sequenceDiagram
    participant App as cytron-cm-imager.exe
    participant UAC as Windows UAC
    participant W as rpi-imager-writer.exe (elevated)
    App->>UAC: ShellExecuteEx "runas" (once per run)
    UAC->>W: start elevated
    App->>W: connect to named pipe
    W->>W: check client exe name, folder,<br/>Authenticode signature, O=, thumbprint
    alt all checks pass
        W-->>App: accept: disk I/O requests served
    else any check fails
        W-->>App: refuse: app cannot write
    end
```

So an **unsigned build starts but can't write**. The allowlist is made of:

- certificates found in `CurrentUser\My` / `LocalMachine\My` whose O= matches
  (`RPI_IMAGER_AUTO_TRUST_SIGNING_CERT`, on by default),
- `IMAGER_SIGNING_CERT_SHA1`, which the script sets to the Cytron
  certificate and which is also passed to `signtool /sha1`,
- `RPI_IMAGER_TRUSTED_SIGNER_THUMBPRINTS`, a semicolon-separated list of
  extras (use it while rotating certificates).

**Developer builds without the Cytron certificate:** create a self-signed
code-signing certificate with O=Cytron Technologies in `CurrentUser\My` and
pass its thumbprint to the script:

```powershell
$c = New-SelfSignedCertificate -Type CodeSigningCert -CertStoreLocation Cert:\CurrentUser\My `
       -Subject "CN=Cytron CM Imager (dev), O=Cytron Technologies"
powershell -ExecutionPolicy Bypass -File build-windows.ps1 -Installer -CertThumbprint $c.Thumbprint
```

The build signs with it and trusts it. Windows only accepts the signature
(and the writer helper only lets the app write) on a machine where that
certificate is also in *Trusted Root Certification Authorities*, so the
result is for that machine only.

Set `RPI_IMAGER_DISABLE_WINDOWS_HELPER=ON` to leave the helper out. The app
then uses upstream's older in-process write path. That's for debugging only,
not for releases.

### Building in VS Code instead

Open the folder with the CMake Tools extension, point it at `src/`, and pass
the same `-D` arguments as `build-windows.ps1`. Pick `MinSizeRel` and build
the `inno_installer` target for an installer.

## Version number

`src/cytron-version.txt` (for example `1.0.0-beta`) overrides `git describe`.
It sets the window title, the installer's file name, and the Windows
VERSIONINFO, which uses the leading `X.Y.Z`.

## Useful CMake options

| Option | Default | |
|---|---|---|
| `ENABLE_TELEMETRY` | OFF | Raspberry Pi's telemetry endpoint. Keep it off |
| `ENABLE_CHECK_VERSION` | OFF | The prompt is disabled in QML regardless |
| `BUILD_TESTING` | OFF | Builds the test suite (`-DBUILD_TESTING=ON`) |
| `ENABLE_TEST_HOOKS` | OFF | Needed for the screenshot harnesses |
| `ENABLE_INNO_INSTALLER` | OFF (script: ON) | `inno_installer` target |
| `IMAGER_SIGNED_APP` | OFF (script: ON) | Sign binaries with `signtool` |

## Linux and macOS

Upstream's tooling is still in the tree:

- Linux: `debian/release.sh` (rootless bookworm chroots via `mmdebstrap`;
  `debian/release.sh status` first), or `create-appimage.sh` after
  `qt/build-qt.sh`. A quick development build:
  `cmake -B build -G Ninja src -DQt6_ROOT=<qt>/gcc_64 && cmake --build build`.
- macOS: `qt/build-qt-macos.sh`, then configure with `-DIMAGER_SIGNED_APP=ON
  -DIMAGER_SIGNING_IDENTITY=<Developer ID CN> -DIMAGER_NOTARIZE_APP=ON`.

Neither has been built or tested for Cytron CM Imager. Packaging still uses
upstream's names (`rpi-imager` package, `com.raspberrypi.rpi-imager` metainfo,
the `doc/man/rpi-imager.1` man page), and the Linux helper's identity hasn't
been changed. Rebrand those before shipping either platform.
