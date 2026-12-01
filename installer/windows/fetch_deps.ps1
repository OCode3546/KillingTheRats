# Windows build dependencies (used by CI, desktop and release workflows).
#
#  - ClamAV: the official signed build from Cisco Talos (headers, clamav.lib,
#    libclamav.dll + every DLL it needs, freshclam.exe). vcpkg's port is the
#    old 0.103 library without freshclam.
#  - OpenSSL headers/import libs and YARA: vcpkg (x64-windows). Their
#    libcrypto-3-x64.dll has the same name and ABI as the one ClamAV ships.
#
#   installer\windows\fetch_deps.ps1 [-ClamAvVersion 1.5.5]
# Sets CLAMAV_ROOT, OPENSSL_ROOT_DIR, YARA_ROOT and VCPKG_TOOLCHAIN for later
# GitHub Actions steps (or prints them when run by hand).
param([string]$ClamAvVersion = '1.5.5')
$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$deps = Join-Path $root 'third_party\windows'
New-Item -ItemType Directory -Force $deps | Out-Null

$name = "clamav-$ClamAvVersion.win.x64"
$clam = Join-Path $deps $name
if (-not (Test-Path (Join-Path $clam 'include\clamav.h'))) {
  $zip = Join-Path $deps "$name.zip"
  Invoke-WebRequest "https://github.com/Cisco-Talos/clamav/releases/download/clamav-$ClamAvVersion/$name.zip" -OutFile $zip
  Expand-Archive $zip -DestinationPath $deps -Force
  Remove-Item $zip
}
if (-not (Test-Path (Join-Path $clam 'freshclam.exe'))) { throw "unexpected ClamAV zip layout in $clam" }

$vcpkgRoot = if ($env:VCPKG_INSTALLATION_ROOT) { $env:VCPKG_INSTALLATION_ROOT } else { $env:VCPKG_ROOT }
if (-not $vcpkgRoot) { throw 'vcpkg not found (set VCPKG_ROOT)' }
& "$vcpkgRoot\vcpkg.exe" install openssl:x64-windows yara:x64-windows
if ($LASTEXITCODE -ne 0) { throw 'vcpkg install failed' }
$installed = Join-Path $vcpkgRoot 'installed\x64-windows'

$vars = [ordered]@{
  CLAMAV_ROOT      = $clam
  OPENSSL_ROOT_DIR = $installed
  YARA_ROOT        = $installed
  VCPKG_TOOLCHAIN  = Join-Path $vcpkgRoot 'scripts\buildsystems\vcpkg.cmake'
}
foreach ($k in $vars.Keys) {
  Set-Item "env:$k" $vars[$k]
  if ($env:GITHUB_ENV) { "$k=$($vars[$k])" | Out-File -Append -Encoding utf8 $env:GITHUB_ENV } else { "$k=$($vars[$k])" }
}
# DLLs for running tests: ClamAV's first, then vcpkg's (yara, ...).
if ($env:GITHUB_PATH) {
  $clam | Out-File -Append -Encoding utf8 $env:GITHUB_PATH
  (Join-Path $installed 'bin') | Out-File -Append -Encoding utf8 $env:GITHUB_PATH
}
