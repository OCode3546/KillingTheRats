# Signs Windows binaries (Phase 9). Two ways, picked by environment:
#
#  1. Azure Trusted Signing (recommended, no hardware token):
#       $env:TRUSTED_SIGNING_ENDPOINT   e.g. https://weu.codesigning.azure.net
#       $env:TRUSTED_SIGNING_ACCOUNT    the Trusted Signing account name
#       $env:TRUSTED_SIGNING_PROFILE    the certificate profile name
#       plus AZURE_TENANT_ID / AZURE_CLIENT_ID / AZURE_CLIENT_SECRET for the service principal
#       and the Microsoft.Trusted.Signing.Client dlib (TRUSTED_SIGNING_DLIB, or found via NuGet).
#  2. A code signing certificate in a .pfx:
#       $env:SIGN_PFX (path or base64), $env:SIGN_PFX_PASSWORD
#
#   installer\windows\sign.ps1 file1.exe file2.dll ...
param([Parameter(Mandatory = $true, ValueFromRemainingArguments = $true)][string[]]$Files)
$ErrorActionPreference = 'Stop'

function Find-SignTool {
  if ($env:SIGNTOOL -and (Test-Path $env:SIGNTOOL)) { return $env:SIGNTOOL }
  $kits = Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\bin'
  $tool = Get-ChildItem -Path $kits -Recurse -Filter signtool.exe -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -match '\\x64\\' } | Sort-Object FullName -Descending | Select-Object -First 1
  if (-not $tool) { throw 'signtool.exe not found (install the Windows SDK or set SIGNTOOL)' }
  return $tool.FullName
}

$signtool = Find-SignTool
$timestamp = 'http://timestamp.acs.microsoft.com'
$common = @('sign', '/v', '/fd', 'SHA256', '/tr', $timestamp, '/td', 'SHA256')

if ($env:TRUSTED_SIGNING_ACCOUNT) {
  $dlib = $env:TRUSTED_SIGNING_DLIB
  if (-not $dlib) {
    $pkg = Join-Path $env:TEMP 'trusted-signing'
    nuget install Microsoft.Trusted.Signing.Client -OutputDirectory $pkg -NonInteractive | Out-Null
    $dlib = (Get-ChildItem $pkg -Recurse -Filter Azure.CodeSigning.Dlib.dll | Where-Object { $_.FullName -match 'x64' } | Select-Object -First 1).FullName
  }
  $meta = Join-Path $env:TEMP 'trusted-signing.json'
  @{ Endpoint = $env:TRUSTED_SIGNING_ENDPOINT; CodeSigningAccountName = $env:TRUSTED_SIGNING_ACCOUNT;
     CertificateProfileName = $env:TRUSTED_SIGNING_PROFILE } | ConvertTo-Json | Set-Content $meta
  $signArgs = $common + @('/dlib', $dlib, '/dmdf', $meta)
} elseif ($env:SIGN_PFX) {
  $pfx = $env:SIGN_PFX
  if (-not (Test-Path $pfx)) {
    $pfx = Join-Path $env:TEMP 'ktr-sign.pfx'
    [IO.File]::WriteAllBytes($pfx, [Convert]::FromBase64String($env:SIGN_PFX))
  }
  $signArgs = $common + @('/f', $pfx, '/p', $env:SIGN_PFX_PASSWORD)
} else {
  Write-Warning 'No signing credentials (TRUSTED_SIGNING_* or SIGN_PFX): files stay unsigned.'
  exit 0
}

foreach ($f in $Files) {
  & $signtool @signArgs $f
  if ($LASTEXITCODE -ne 0) { throw "signing failed: $f" }
  & $signtool verify /pa /v $f | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "signature does not verify: $f" }
}
