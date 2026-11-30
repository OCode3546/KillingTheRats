# Packaging, signing and updates (Phase 9)

Releases are built by [`.github/workflows/release.yml`](../.github/workflows/release.yml) when you push a
`v*` tag whose number matches `version:` in `app/pubspec.yaml` and `kAppVersion` in
`app/lib/app/version.dart`. This folder holds what that workflow runs, so each step also works by hand.

## macOS

```sh
DEPS=$PWD/third_party/universal installer/macos/build_clamav_universal.sh   # once (universal ClamAV, OpenSSL, YARA)
DEPS=$PWD/third_party/universal installer/macos/build_release.sh           # universal hs-agent
cd app && CLAMAV_ROOT=$PWD/../third_party/universal flutter build macos --release \
  --dart-define=KTR_UPDATE_FEED=https://github.com/OWNER/REPO/releases/latest/download/appcast.xml
cd .. && SIGN_IDENTITY="Developer ID Application: Name (TEAMID)" NOTARY_PROFILE=ktr-notary \
  installer/macos/sign_and_notarize.sh app/build/macos/Build/Products/Release/killingtherats.app KillingTheRats.dmg
```

What ends up in the bundle (`app/macos/scripts/bundle_clamav.sh` runs `bundle_app.sh` for Release builds):

```
KillingTheRats.app/Contents/
  MacOS/killingtherats, hs-agent, freshclam
  Frameworks/            hs_core_ffi.framework, FlutterMacOS, Sparkle, libclamav, libfreshclam,
                         libclammspack, libcrypto, libssl, libyara, libpcre2, libjson-c, … (all @rpath)
  Library/LaunchAgents/nl.killingtherats.agent.plist   (SMAppService: hs-agent at login)
  Resources/rules/yara/  *.yar + MANIFEST.sha256
```

- App Sandbox **off** (an antivirus reads arbitrary files; not for the Mac App Store), Hardened Runtime
  **on** with library validation (every dylib is signed with the same Team ID).
- `relocate_dylibs.py` fails the build if any library still points outside the bundle.
- `sign_and_notarize.sh` signs deepest first, verifies, notarizes the app, staples, builds a DMG with
  an Applications link, then signs and notarizes the DMG. `SIGN_IDENTITY=-` signs ad hoc for a local
  test (without the hardened runtime, because ad hoc signatures have no Team ID).
- One-time notarization setup: `xcrun notarytool store-credentials ktr-notary --apple-id … --team-id …`.

## Windows

```powershell
vcpkg install clamav:x64-windows openssl:x64-windows yara:x64-windows
$env:CLAMAV_ROOT = "$env:VCPKG_ROOT\installed\x64-windows"
installer\windows\build.ps1 -Version 0.9.0 -Feed https://github.com/OWNER/REPO/releases/latest/download/appcast.xml
```

- `flutter build windows` puts `hs_core_ffi.dll`, `hs-agent.exe`, `freshclam.exe`, the ClamAV/OpenSSL/YARA
  DLLs and `data\rules\yara` next to `killingtherats.exe`.
- `sign.ps1` signs with **Azure Trusted Signing** (`TRUSTED_SIGNING_*` + `AZURE_*` variables) or a
  `.pfx` (`SIGN_PFX`, `SIGN_PFX_PASSWORD`), always with an RFC 3161 timestamp. Our own binaries, the
  uninstaller and the setup `.exe` are signed; vendor DLLs keep their own signatures.
- `KillingTheRats.iss` (Inno Setup 6) installs per user into `%LOCALAPPDATA%\Programs\KillingTheRats`
  without administrator rights, adds `hs-agent.exe` to the `Run` key and starts it. The uninstaller
  stops the agent and the app, removes both `Run` values and asks whether to keep quarantine and
  history (`%LOCALAPPDATA%\KillingTheRats\quarantine` and `killingtherats.sqlite`).

### If Microsoft Defender or SmartScreen flags a release

Antivirus tools often look suspicious to other antivirus engines (they read every file, quarantine
files, and start at login). After each release:

1. Check the signed setup and `hs-agent.exe` on VirusTotal (upload is fine: they are public builds).
2. If Defender detects them, submit both at <https://www.microsoft.com/wdsi/filesubmission> as
   **Software developer → Incorrect detection**, with the release URL and a note that it's an
   open-source ClamAV front end.
3. SmartScreen reputation builds up per signing certificate; Trusted Signing and EV certificates
   start with more trust than a fresh OV certificate.

## Updates (Sparkle / WinSparkle)

- Generate the update key pair once with Sparkle's `bin/generate_keys`. Store the private key as the
  `SPARKLE_PRIVATE_KEY` secret and the public key as `SPARKLE_PUBLIC_KEY`. The public key goes into
  the app at build time: `SUPublicEDKey` in `Info.plist` (macOS) and the `EdDSAPub` resource in
  `Runner.rc` (Windows). An app built without it refuses every update.
- `release.yml` signs the DMG and the setup with `sign_update`, and `appcast/make_appcast.py` writes one
  `appcast.xml` with a macOS and a Windows enclosure per release (older releases are kept). It is
  uploaded with the release, so `…/releases/latest/download/appcast.xml` always points at the newest.
- The app checks once a day and from Settings → Maintenance → *Check for updates…*.

To test an update end to end: publish `v0.9.0`, install it, publish `v0.9.1`, then use *Check for
updates…* in the installed app.

## Secrets used by release.yml

| Secret | Used for |
|---|---|
| `MACOS_CERT_P12`, `MACOS_CERT_PASSWORD`, `MACOS_SIGN_IDENTITY` | Developer ID signing |
| `APPLE_ID`, `APPLE_TEAM_ID`, `APPLE_APP_PASSWORD` | Notarization |
| `TRUSTED_SIGNING_ENDPOINT`, `TRUSTED_SIGNING_ACCOUNT`, `TRUSTED_SIGNING_PROFILE`, `AZURE_TENANT_ID`, `AZURE_CLIENT_ID`, `AZURE_CLIENT_SECRET` | Windows signing (or `SIGN_PFX` + `SIGN_PFX_PASSWORD`) |
| `SPARKLE_PRIVATE_KEY`, `SPARKLE_PUBLIC_KEY` | Update signatures |

Without the signing secrets the workflow still builds everything but publishes a **draft** release.
