# Builds, signs and packages KillingTheRats for Windows (Phase 9).
#
#   $env:CLAMAV_ROOT = 'C:\vcpkg\installed\x64-windows'   # ClamAV + OpenSSL + YARA DLLs, freshclam.exe
#   installer\windows\build.ps1 -Version 0.9.0 [-Feed https://.../appcast.xml]
#
# Output: build\installer\KillingTheRats-<version>-setup.exe (signed when
# signing credentials are set, see sign.ps1).
param(
  [Parameter(Mandatory = $true)][string]$Version,
  [string]$Feed = ''
)
$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')

Push-Location (Join-Path $root 'app')
try {
  $defines = @()
  if ($Feed) { $defines += "--dart-define=KTR_UPDATE_FEED=$Feed" }
  flutter build windows --release @defines
  if ($LASTEXITCODE -ne 0) {
    # MSBuild only says "cmake_install.cmake exited with code 1"; rerun the
    # install script so the log shows CMake's actual message.
    $install = 'build\windows\x64\cmake_install.cmake'
    if (Test-Path $install) {
      Push-Location 'build\windows\x64'
      try { cmake -DBUILD_TYPE=Release -P cmake_install.cmake } finally { Pop-Location }
    }
    throw 'flutter build windows failed'
  }
} finally { Pop-Location }

$out = Join-Path $root 'app\build\windows\x64\runner\Release'
foreach ($required in 'killingtherats.exe', 'hs_core_ffi.dll', 'hs-agent.exe', 'freshclam.exe', 'certs\clamav.crt', 'data\rules\yara\MANIFEST.sha256') {
  if (-not (Test-Path (Join-Path $out $required))) { throw "missing from the build: $required" }
}

# Sign our own binaries (third-party DLLs keep their vendor signatures).
$ours = 'killingtherats.exe', 'hs_core_ffi.dll', 'hs-agent.exe' | ForEach-Object { Join-Path $out $_ }
& (Join-Path $PSScriptRoot 'sign.ps1') @ours

$iscc = Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 6\ISCC.exe'
if (-not (Test-Path $iscc)) { throw 'Inno Setup 6 not found (choco install innosetup)' }
$signArg = @()
if ($env:TRUSTED_SIGNING_ACCOUNT -or $env:SIGN_PFX) {
  # Inno signs the uninstaller through this command; $f is the file.
  $signArg = @("/Sktr=powershell -NoProfile -ExecutionPolicy Bypass -File `"$PSScriptRoot\sign.ps1`" `$f", '/DSignTool=ktr')
}
& $iscc "/DAppVersion=$Version" "/DSourceDir=$out" @signArg (Join-Path $PSScriptRoot 'KillingTheRats.iss')
if ($LASTEXITCODE -ne 0) { throw 'ISCC failed' }
$setup = Join-Path $root "build\installer\KillingTheRats-$Version-setup.exe"
& (Join-Path $PSScriptRoot 'sign.ps1') $setup
Write-Host "built $setup"
