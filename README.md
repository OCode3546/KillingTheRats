# KillingTheRats

Personal antivirus for macOS and Windows: a Flutter UI on top of a C scanning core (`hs_core`) that uses ClamAV.
See [ROADMAP.md](ROADMAP.md) for the plan.

```
app/                   Flutter desktop app (UI, Riverpod state, drift database, tray/notifications)
packages/hs_core_ffi/  dart:ffi bindings, background scan isolate, folder watcher
core/                  C core: engine, scan walker (thread pool, scan cache), encoded quarantine vault, folder
                       watcher, YARA + hash lists, startup items + code signatures, hscan CLI
core/agent/            hs-agent: the separate scanner process the app talks to (JSON lines over loopback TCP)
core/fuzz/             libFuzzer targets for every parser that reads outside data
rules/yara/            YARA rules shipped with the app (self-test + curated "suspicious" rules, MANIFEST.sha256)
installer/             packaging, signing, notarization, Inno Setup, appcast (see installer/README.md)
```

What works today (v0.9): Quick/Full/Custom scans, scan history, an encoded quarantine with restore and
permanent delete, automatic signature updates (bundled `freshclam`), a tray/menu bar icon, notifications,
start at login, scheduled scans, real-time protection of watched folders (Downloads and Desktop by default),
and extra detection layers after ClamAV: YARA rules, known-malware hash lists (MalwareBazaar), optional
VirusTotal hash lookups, and a Startup Items screen that checks the code signature of everything that starts
with the computer.

Since Phase 8 the engine runs in its own process, **hs-agent**: a crash in libclamav only takes down the agent,
the app shows *Restarting protection…* and starts it again, and protection keeps running when the app is
closed. Phase 10 added a scan cache (repeat scans skip unchanged files), multi-threaded scans, quiet mode for
full-screen apps, pausing on battery, threat details, CSV/PDF reports, monthly statistics, settings
import/export, a Dutch translation (in progress) and keyboard shortcuts (Cmd/Ctrl + 1…7).

## Prerequisites

| | macOS | Windows |
|---|---|---|
| Flutter (stable) | ✔ | ✔ |
| C toolchain | Xcode + CocoaPods | Visual Studio 2022 (C++ workload) |
| CMake ≥ 3.20 | `brew install cmake` | installer or VS |
| ClamAV | `brew install clamav` | `vcpkg install clamav:x64-windows openssl:x64-windows` |
| YARA (optional) | `brew install yara` | `vcpkg install yara:x64-windows` |

Without libyara the core still builds (`-DHS_WITH_YARA=OFF` forces that) and the YARA switch in Settings is
unavailable.

## Data folder

- macOS: `~/Library/Application Support/KillingTheRats/`
- Windows: `%LOCALAPPDATA%\KillingTheRats\`

```
db/                     ClamAV signatures (downloaded by the app)
quarantine/             vault: XOR-encoded items named by UUID (0700 folder, 0600 files)
logs/                   freshclam.log, agent.log, agent-crash.log, agent-supervisor.log, app-crash.log
agent.json              hs-agent's port and token (0600; only while it runs)
agent-state.json        what hs-agent restores after a restart (watched folders, rules, hash lists)
agent-pending.jsonl     watcher findings waiting for the app
scan-cache.bin          files known to be clean (size, mtime, SHA-256, signature fingerprint)
freshclam.conf          written by the app on every update
killingtherats.sqlite   history, quarantine index, settings (SQLite, WAL mode)
rules/user/             your own YARA rules (*.yar / *.yara), loaded after the bundled ones
hashlists/              SHA-256 lists: malwarebazaar.txt (downloaded) plus any *.txt you add
startup-disabled/       LaunchAgents switched off from the Startup Items screen (macOS)
```

## Detection layers (Phase 7)

Every file ClamAV finds clean is also checked against the hash lists and then the YARA rules, in manual scans
and in real-time protection. Matches from rules with `meta: severity = "suspicious"` are shown as
**Suspicious** and are never quarantined automatically. See [rules/yara/README.md](rules/yara/README.md).

- **MalwareBazaar**: since October 2026 abuse.ch exports need a free Auth-Key (auth.abuse.ch). Enter it in
  Settings → Detection; the app then fetches the recent-additions CSV every 12 hours and merges it into
  `hashlists/malwarebazaar.txt`.
- **VirusTotal** (off by default): enter your own API key. Only the SHA-256 is sent (a GET to
  `/api/v3/files/<sha256>`), at most 4 lookups a minute.
- **Startup Items**: macOS LaunchAgents/LaunchDaemons (+ Login Items on request, via System Events); Windows
  Run/RunOnce keys, Startup folders and scheduled tasks. User items can be turned off and back on.

## hs-agent (Phase 8)

The app starts `hs-agent` (next to the app, or `core/build/hs-agent` in development) and talks to it over
`127.0.0.1` with newline-delimited JSON. `agent.json` in the data folder (mode 0600) holds the port and a random
token; the first message must be `{"cmd":"hello","token":…}`. Every path in a request must be absolute and free
of `..`. The agent restores its watcher and detection layers from `agent-state.json`, keeps watcher findings in
`agent-pending.jsonl` while no app is connected, and logs to `logs/agent.log` (`logs/agent-crash.log` on a
crash). It refuses to run as root/administrator.

```sh
./core/build/hs-agent --data /tmp/ktr-data          # usually started by the app or the login item
flutter run -d macos --dart-define=KTR_IN_PROCESS=true   # pre-Phase 8 mode: engine inside the app
```

## Signatures

On first run the app downloads signatures with `freshclam` and then checks for updates every 4 hours
(configurable; never more than once an hour). The build bundles `freshclam`: on macOS
`app/macos/scripts/bundle_clamav.sh` copies Homebrew's into `KillingTheRats.app/Contents/MacOS`, on Windows the
plugin installs `freshclam.exe` from `CLAMAV_ROOT` next to the app. Set `KTR_FRESHCLAM` to use another binary.
To download by hand instead:

```sh
freshclam --datadir="$HOME/Library/Application Support/KillingTheRats/db"
```

## C core and `hscan`

```sh
cmake -S core -B core/build -DCMAKE_BUILD_TYPE=Debug
cmake --build core/build -j
ctest --test-dir core/build --output-on-failure     # hermetic: uses a generated EICAR test signature

./core/build/hscan --db "$HOME/Library/Application Support/KillingTheRats/db" ~/Downloads
./core/build/hscan --quarantine /tmp/vault ~/Downloads   # move threats into a vault
./core/build/hscan --watch ~/Downloads                    # real-time mode until Ctrl+C (add --quarantine DIR)
./core/build/hscan --yara rules/yara --hashes my.txt ~/Downloads   # extra layers
./core/build/hscan --startup                               # startup items and their signatures
```

The C tests include the folder watcher (EICAR detected within 5 s, 50 quick saves scanned once, a slowly
written file scanned once). `HS_TEST_BIG=1` makes the last one write 2 GB.

Sanitizers: add `-DHS_SANITIZE=ON` (and `-DHS_WERROR=ON`).

Fuzzing (needs Homebrew's LLVM for libFuzzer):

```sh
cmake -S core -B core/build-fuzz -DHS_FUZZ=ON -DHS_CORE_BUILD_TESTS=OFF -DHS_CORE_BUILD_CLI=OFF \
  -DHS_CORE_BUILD_AGENT=OFF -DCMAKE_C_COMPILER=$(brew --prefix llvm)/bin/clang
cmake --build core/build-fuzz -j
core/fuzz/run_parallel.sh core/build-fuzz 3600     # all six targets for an hour
```

After editing the bundled YARA rules, run `rules/yara/update_manifest.sh`: the core refuses a rule folder that
doesn't match its `MANIFEST.sha256`.

Windows: pass `-DCMAKE_TOOLCHAIN_FILE=<vcpkg>/scripts/buildsystems/vcpkg.cmake -DCLAMAV_ROOT=<vcpkg>/installed/x64-windows`.

## App

```sh
cd app
flutter run -d macos                                  # or -d windows
flutter run -d macos --dart-define=KTR_FAKE_SCANNER=true   # UI only, scripted fake scans
```

Closing the window keeps the app running in the menu bar / system tray (Settings → General). `--hidden` starts it
in the tray without a window; start at login uses that. Only one copy runs: starting it again brings the window
to the front.

Windows builds need `CLAMAV_ROOT` (folder with `include/`, `lib/` and the ClamAV DLLs) and, if CMake can't find
OpenSSL, `OPENSSL_ROOT_DIR` set in the environment.

## Tests

```sh
# App: unit, widget and golden tests (fake scanner)
cd app && flutter test

# FFI bridge against a host build of the core
cmake -S core -B core/build-shared -DHS_CORE_SHARED=ON -DHS_CORE_BUILD_TESTS=OFF && cmake --build core/build-shared
HS_CORE_LIB=$PWD/core/build-shared/libhs_core.dylib flutter test   # in packages/hs_core_ffi and in app/

# The app against a real hs-agent (scan, quarantine, watcher, kill -9 and restart)
cmake --build core/build && HS_AGENT_BIN=$PWD/core/build/hs-agent flutter test test/agent_test.dart   # in app/

# End-to-end on a desktop build
cd app && flutter test integration_test -d macos
```

Tests never use real malware: EICAR is assembled at runtime from two halves, and a one-line `.hdb` signature
database is generated so no download is needed.

## Database code

`app/lib/data/database.g.dart` is generated by drift. After changing `database.dart`:

```sh
cd app && dart run build_runner build --delete-conflicting-outputs && dart format lib/data
```

## Bindings

After changing `core/include/hs_core.h`:

```sh
cd packages/hs_core_ffi && dart run ffigen --config ffigen.yaml
```

## Packaging and releases

See [installer/README.md](installer/README.md): universal ClamAV build, bundling with `@rpath`, Developer ID
signing and notarization, the Inno Setup installer, Windows signing, Sparkle/WinSparkle updates and the
`release.yml` secrets.

## Translations

Strings live in `app/lib/l10n/app_en.arb` (template) and `app_nl.arb`; `flutter gen-l10n` (also run by every
build) writes `lib/l10n/generated/`.

## Licence

GPL-2.0 ([LICENSE](LICENSE)), because the app links ClamAV (GPLv2). Bundled components:
[THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md). See ROADMAP §11.
