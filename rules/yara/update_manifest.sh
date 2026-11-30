#!/bin/sh
# Regenerates MANIFEST.sha256 after editing the bundled rules. The app refuses
# to load this folder when a rule file doesn't match it (Phase 8 integrity check).
set -eu
cd "$(dirname "$0")"
{
  echo "# SHA-256 of every bundled rule file. Regenerate with ./update_manifest.sh"
  find . -type f \( -name '*.yar' -o -name '*.yara' \) | sed 's|^\./||' | LC_ALL=C sort | while read -r f; do
    if command -v sha256sum >/dev/null 2>&1; then sha256sum "$f"; else shasum -a 256 "$f"; fi
  done
} > MANIFEST.sha256
cat MANIFEST.sha256
