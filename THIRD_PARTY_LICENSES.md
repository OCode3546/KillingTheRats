# Third-party components

KillingTheRats is distributed under the GNU General Public License, version 2 or later
([LICENSE](LICENSE)), because it links ClamAV's `libclamav` (GPLv2). The corresponding source code
is this repository at the tag of each release.

Components shipped inside the installers (Phase 9 bundles them next to the app):

| Component | Used for | Licence |
|---|---|---|
| ClamAV (`libclamav`, `libfreshclam`, `freshclam`) | Detection engine, signature updates | GPL-2.0-only, with an exception for linking OpenSSL |
| libclammspack (part of ClamAV) | CAB/CHM unpacking | LGPL-2.1 |
| OpenSSL 3 / 4 | SHA-256, TLS for freshclam | Apache-2.0 (linked under ClamAV's OpenSSL exception) |
| YARA (`libyara`) | Extra detection rules | BSD-3-Clause |
| PCRE2 | Regular expressions in signatures | BSD-3-Clause (with PCRE2 exception) |
| json-c | ClamAV metadata | MIT |
| libxml2, zlib, bzip2, libiconv | ClamAV file parsing (system libraries on macOS) | MIT / Zlib / bzip2 / LGPL-2.1 |
| Flutter engine and framework | User interface | BSD-3-Clause |
| Sparkle (macOS) / WinSparkle (Windows) via `auto_updater` | App updates | MIT |
| Dart packages (riverpod, go_router, drift, sqlite3, window_manager, tray_manager, nativeapi, file_selector, desktop_drop, archive, pdf, intl, path) | App | BSD-3-Clause / MIT / Apache-2.0 |
| SQLite | History database | Public domain |

`flutter build` also writes the complete list of Dart package licences into the app
(`NOTICES`, shown by Flutter's licence page).

Before a public release, read the actual licence texts for the exact versions you ship; the
ClamAV source tree's `COPYING/` folder lists every component it vendors.
