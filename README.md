<div align="center">

# 🐀 KillingTheRats

**An open-source personal antivirus for macOS and Windows.**
A clean Flutter app on top of a hardened C scanning core, powered by the ClamAV engine.

[![CI](https://github.com/OCode3546/KillingTheRats/actions/workflows/ci.yml/badge.svg)](https://github.com/OCode3546/KillingTheRats/actions/workflows/ci.yml)
[![Desktop builds](https://github.com/OCode3546/KillingTheRats/actions/workflows/desktop.yml/badge.svg)](https://github.com/OCode3546/KillingTheRats/actions/workflows/desktop.yml)
[![License: GPL v2](https://img.shields.io/badge/license-GPL--2.0-blue.svg)](LICENSE)
![Platforms](https://img.shields.io/badge/platforms-macOS%2013%2B%20%7C%20Windows%2010%2F11-lightgrey)
![Flutter](https://img.shields.io/badge/Flutter-desktop-02569B?logo=flutter)
![C11](https://img.shields.io/badge/core-C11-A8B9CC?logo=c)

[Features](#features) · [How it works](#how-it-works) · [Getting started](#getting-started) ·
[Documentation](#documentation) · [Privacy](#privacy) · [Contributing](#contributing)

</div>

> [!IMPORTANT]
> **Pre-release (v0.9).** Everything below is built and tested on macOS. The Windows code and the signed
> installers are still being verified, and there is no signed release yet. KillingTheRats runs *alongside*
> Microsoft Defender or macOS XProtect as an extra layer; it doesn't replace them.

## Features

| | |
|---|---|
| 🔍 **On-demand scans** | Quick, Full and Custom scans (folder picker or drag and drop), looking inside archives, PDFs and Office files. Multi-threaded, with a scan cache so repeat scans skip files that haven't changed. |
| 🛡️ **Real-time protection** | Watches Downloads, Desktop and any folder you add, and scans new files within seconds of being written. Optional automatic quarantine. |
| 🔐 **Ransomware alarm** | Warns right away when many watched files are suddenly rewritten with encrypted-looking content or a ransom note appears, even for ransomware no signature knows yet. |
| 🧱 **Crash-proof engine** | Scanning runs in a separate process (`hs-agent`). If a malicious file crashes the engine, the app restarts it and keeps protecting you, even with its window closed. |
| 🧬 **Layered detection** | ClamAV signatures, then curated YARA rules, known-malware hash lists (MalwareBazaar) and optional VirusTotal lookups that send only a file's hash. |
| 📦 **Safe quarantine** | Threats are encoded into a private vault so they can't run; restore or delete them at any time. |
| 🚀 **Startup items** | Lists everything that starts with your computer, checks each code signature and flags what looks out of place. |
| 🔄 **Always up to date** | Signatures update automatically every few hours; the app updates itself through signed Sparkle/WinSparkle feeds. |
| 🎮 **Stays out of your way** | Tray / menu-bar app, scheduled scans at low priority, quiet mode while a game or full-screen app runs, pausing on battery. |
| 📊 **Clear reporting** | Plain-language threat details, scan history, monthly statistics, CSV/PDF exports and a diagnostics bundle for bug reports. |
| ♿ **Accessible** | Light and dark themes checked for contrast, screen-reader labels, keyboard navigation (Cmd/Ctrl + 1…7). Fully translated into English and Dutch. |

## How it works

```
┌───────────────────────────┐   JSON lines over 127.0.0.1    ┌────────────────────────────────┐
│ KillingTheRats (Flutter)  │  + per-session secret token    │ hs-agent (C)                   │
│ UI · history · settings   │ ◄────────────────────────────► │ ClamAV engine · YARA · hashes  │
│ tray · notifications      │                                │ folder watcher · ransomware    │
│ SQLite (drift)            │   restarts the agent if it     │ alarm · scan cache · vault     │
└───────────────────────────┘   crashes                      └────────────────────────────────┘
```

- **App** — Flutter (Material 3) with Riverpod. Every screen talks to services behind interfaces, so the same
  UI works with the separate agent, an in-process engine or test fakes.
- **Core** — `hs_core`, a C11 library on top of `libclamav`: directory walking, a worker pool, the encoded
  vault, FSEvents / `ReadDirectoryChangesW` watchers, YARA and hash-list layers and code-signature checks.
- **Agent** — `hs-agent` owns the ~1 GB engine, validates every request, runs as the normal user only and
  restores protection on its own after a restart or at login.
- **Security work** — `-Wall -Wextra -Werror`, ASan/UBSan and ThreadSanitizer in CI, and libFuzzer targets for
  every parser that reads outside data (run for an hour without findings).

See the [roadmap](ROADMAP.md) for the full architecture and the reasoning behind each layer.

## Getting started

There are no signed downloads yet. CI builds unsigned test versions on every push: open the latest
[Desktop builds](https://github.com/OCode3546/KillingTheRats/actions/workflows/desktop.yml) run and download
`macos-test-dmg` or `windows-test-installer` from its artifacts. Unsigned builds trigger Gatekeeper or
SmartScreen warnings.

### Build from source (macOS)

```sh
brew install cmake clamav yara
git clone https://github.com/OCode3546/KillingTheRats.git && cd KillingTheRats

cmake -S core -B core/build && cmake --build core/build -j      # C core, hscan CLI and hs-agent
ctest --test-dir core/build                                       # hermetic tests, no downloads

cd app && flutter run -d macos                                    # needs Xcode
```

Windows uses Visual Studio 2022 and `vcpkg install clamav openssl yara` (x64-windows). The full
instructions, including the command-line scanner `hscan` and every test suite, are in the
[development guide](docs/DEVELOPMENT.md).

> [!TIP]
> `flutter run -d macos --dart-define=KTR_FAKE_SCANNER=true` starts the UI with scripted scans, without the
> native engine.

## Documentation

| Document | What's in it |
|---|---|
| [docs/USER_GUIDE.md](docs/USER_GUIDE.md) | Using the app: scans, real-time protection, ransomware alerts, quarantine, settings |
| [ROADMAP.md](ROADMAP.md) | Goals, architecture, the stack layer by layer, phases with status, data model, risks |
| [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) | Building, running and testing; data folder layout; `hscan`; fuzzing; code generation |
| [installer/README.md](installer/README.md) | Packaging, code signing, notarization, installers, update feeds, release secrets |
| [rules/yara/README.md](rules/yara/README.md) | The bundled YARA rules and how to add your own |
| [SECURITY.md](SECURITY.md) | How to report a vulnerability |

## Privacy

KillingTheRats works offline apart from three things, and nothing is ever uploaded automatically:

- **Signature downloads** from ClamAV's mirrors (via `freshclam`).
- **MalwareBazaar hash list** (only if you enter a free abuse.ch Auth-Key).
- **VirusTotal lookups** (off by default; only a file's SHA-256 is sent, never the file).

Diagnostics bundles are saved to a file you choose and contain logs only: no history, quarantined files or
API keys.

## Contributing

Issues and pull requests are welcome. Before opening a pull request:

1. Run the C tests (`ctest --test-dir core/build`) and the app tests (`cd app && flutter test`).
2. Run `dart format` and `flutter analyze` on the Dart code.
3. **Never commit real malware.** Tests build the EICAR test file at runtime from two halves.

Security issues: please follow [SECURITY.md](SECURITY.md) instead of opening a public issue.

## License

KillingTheRats is free software under the [GNU General Public License v2.0](LICENSE), because it links
ClamAV's `libclamav` (GPLv2). Bundled third-party components and their licences are listed in
[THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md).

## Acknowledgements

Built on [ClamAV](https://www.clamav.net/), [YARA](https://virustotal.github.io/yara/),
[MalwareBazaar](https://bazaar.abuse.ch/), [Flutter](https://flutter.dev/) and
[Sparkle](https://sparkle-project.org/) / [WinSparkle](https://winsparkle.org/).
