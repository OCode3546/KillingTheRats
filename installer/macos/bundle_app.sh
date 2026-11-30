#!/bin/sh
# Makes KillingTheRats.app self-contained (Phase 9):
#   - hs-agent and freshclam in Contents/MacOS
#   - the hs-agent LaunchAgent plist in Contents/Library/LaunchAgents
#   - bundled YARA rules (+ MANIFEST.sha256) in Contents/Resources/rules/yara
#   - every non-system dylib in Contents/Frameworks with @rpath install names
#
#   installer/macos/bundle_app.sh path/to/KillingTheRats.app [AGENT] [FRESHCLAM]
#
# AGENT defaults to core/build-release/hs-agent (see build_release.sh),
# FRESHCLAM to $CLAMAV_ROOT/bin/freshclam or Homebrew's.
set -eu
APP=${1:?usage: bundle_app.sh App.app [hs-agent] [freshclam]}
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
AGENT=${2:-$ROOT/core/build-release/hs-agent}
FRESHCLAM=${3:-}
if [ -z "$FRESHCLAM" ]; then
  for c in "${CLAMAV_ROOT:-/nonexistent}/bin/freshclam" /opt/homebrew/opt/clamav/bin/freshclam /usr/local/opt/clamav/bin/freshclam; do
    if [ -x "$c" ]; then FRESHCLAM=$c; break; fi
  done
fi
[ -x "$AGENT" ] || { echo "hs-agent not found at $AGENT" >&2; exit 1; }
[ -x "$FRESHCLAM" ] || { echo "freshclam not found (set CLAMAV_ROOT)" >&2; exit 1; }

C="$APP/Contents"
install -m 755 "$AGENT" "$C/MacOS/hs-agent"
install -m 755 "$FRESHCLAM" "$C/MacOS/freshclam"
mkdir -p "$C/Library/LaunchAgents" "$C/Resources/rules"
install -m 644 "$ROOT/app/macos/Runner/LaunchAgents/nl.killingtherats.agent.plist" "$C/Library/LaunchAgents/"
rm -rf "$C/Resources/rules/yara"
mkdir -p "$C/Resources/rules/yara"
cp "$ROOT"/rules/yara/*.yar "$ROOT/rules/yara/MANIFEST.sha256" "$C/Resources/rules/yara/"

# The FFI plugin framework links libclamav too.
BINS="Contents/MacOS/hs-agent Contents/MacOS/freshclam"
for fw in "$C"/Frameworks/hs_core_ffi.framework/Versions/A/hs_core_ffi; do
  [ -f "$fw" ] && BINS="$BINS ${fw#"$APP"/}"
done
# shellcheck disable=SC2086
python3 "$ROOT/installer/macos/relocate_dylibs.py" "$APP" $BINS
echo "bundled into $APP"
