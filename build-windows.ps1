# Build Cytron CM Imager on Windows with the toolchain in C:\Users\<you>\cm-toolchain
# (Qt 6.12.1 MinGW, MinGW 15.1, CMake, Ninja, portable Git, Inno Setup 6).
#
#   powershell -ExecutionPolicy Bypass -File build-windows.ps1            # build app
#   powershell -ExecutionPolicy Bypass -File build-windows.ps1 -Installer # app + installer
#
# -CertThumbprint picks the code-signing certificate (CurrentUser\My or
# LocalMachine\My). It defaults to Cytron's release certificate; pass a
# self-signed dev certificate's thumbprint to build on another machine.
param(
    [string]$Toolchain = "$env:USERPROFILE\cm-toolchain",
    [string]$BuildType = "MinSizeRel",
    [int]$Jobs = 4,   # protobuf/Qt compiles use ~1.5 GB each; keep this low on 16 GB machines
    [switch]$Installer,
    [string]$CertThumbprint = "CF0262D71F6583E520529B2CF70038CCCC716E0C"
)
$ErrorActionPreference = "Continue"

$src   = Join-Path $PSScriptRoot "src"
$build = Join-Path $PSScriptRoot "build"
$qt    = Join-Path $Toolchain "Qt\6.12.1\mingw_64"
$mingw = Join-Path $Toolchain "Qt\Tools\mingw1510_64"

$env:PATH = @(
    (Join-Path $mingw "bin"),
    (Join-Path $qt "bin"),
    (Join-Path $Toolchain "venv\Scripts"),
    (Join-Path $Toolchain "git\cmd"),
    $env:PATH
) -join ";"

cmake -S $src -B $build -G Ninja `
    "-DCMAKE_BUILD_TYPE=$BuildType" `
    "-DQt6_ROOT=$qt" `
    "-DMINGW64_ROOT=$mingw" `
    "-DCMAKE_C_COMPILER=$mingw/bin/gcc.exe" `
    "-DCMAKE_CXX_COMPILER=$mingw/bin/g++.exe" `
    -DENABLE_INNO_INSTALLER=ON `
    "-DINNO_COMPILER=$Toolchain/InnoSetup6/ISCC.exe" `
    -DENABLE_TELEMETRY=OFF `
    -DRPI_IMAGER_DISABLE_WINDOWS_HELPER=OFF `
    -DRPI_IMAGER_SIGNER_ORG="Cytron Technologies" `
    -DIMAGER_SIGNED_APP=ON `
    "-DSIGNTOOL=$Toolchain/signtool.exe" `
    "-DIMAGER_SIGNING_CERT_SHA1=$CertThumbprint" `
    -DBUILD_TESTING=OFF
if ($LASTEXITCODE -ne 0) { throw "CMake configure failed" }

cmake --build $build --parallel $Jobs
if ($LASTEXITCODE -ne 0) { throw "Build failed" }

if ($Installer) {
    # Qt packages fetched without the Qt installer lack this DLL; the Windows copy is the same redistributable.
    $d3d = Join-Path $build "deploy\D3Dcompiler_47.dll"
    if (-not (Test-Path $d3d)) { Copy-Item "$env:SystemRoot\System32\D3DCompiler_47.dll" $d3d }
    cmake --build $build --target inno_installer
    if ($LASTEXITCODE -ne 0) { throw "Installer build failed" }
    Write-Host "Installer: $build\installer"
}
Write-Host "App: $build\deploy\cytron-cm-imager.exe"



