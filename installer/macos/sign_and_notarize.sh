#!/bin/sh
# Signs KillingTheRats.app with a Developer ID certificate and the hardened
# runtime, notarizes it, staples the ticket and builds a signed, notarized
# DMG with a drag-to-Applications layout (Phase 9).
#
#   SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
#   NOTARY_PROFILE=ktr-notary \            # xcrun notarytool store-credentials ktr-notary ...
#   installer/macos/sign_and_notarize.sh build/macos/Build/Products/Release/KillingTheRats.app [out.dmg]
#
# Without NOTARY_PROFILE it signs and builds the DMG but skips notarization
# (useful to test locally; SIGN_IDENTITY=- signs ad hoc).
set -eu
APP=${1:?usage: sign_and_notarize.sh App.app [out.dmg]}
DMG=${2:-$(dirname "$APP")/KillingTheRats.dmg}
IDENTITY=${SIGN_IDENTITY:?set SIGN_IDENTITY (or - for ad hoc)}
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
ENTITLEMENTS="$ROOT/app/macos/Runner/Release.entitlements"
HELPER_ENTITLEMENTS="$ROOT/installer/macos/helper.entitlements"
TS="--timestamp"
RUNTIME="--options runtime"
if [ "$IDENTITY" = "-" ]; then
  # Ad hoc has no Team ID, so the hardened runtime's library validation would
  # refuse our own dylibs. Local testing only.
  echo "warning: ad hoc signing without the hardened runtime (not distributable)"
  TS="--timestamp=none"
  RUNTIME=""
fi

# shellcheck disable=SC2086
sign() { codesign --force $RUNTIME $TS --sign "$IDENTITY" "$@"; }

# Deepest first: loose dylibs, nested frameworks, helper executables, then the app.
find "$APP/Contents/Frameworks" -type f \( -name '*.dylib' -o -perm -u+x \) ! -path '*/_CodeSignature/*' \
  ! -path '*.framework/*' -print | while read -r f; do sign "$f"; done
find "$APP/Contents/Frameworks" -type d -name '*.framework' -prune | while read -r fw; do
  # Sparkle ships XPC services and an updater app inside its framework.
  find "$fw" -depth \( -name '*.xpc' -o -name '*.app' \) -print | while read -r inner; do sign "$inner"; done
  sign "$fw"
done
for helper in hs-agent freshclam; do
  sign --entitlements "$HELPER_ENTITLEMENTS" "$APP/Contents/MacOS/$helper"
done
sign --entitlements "$ENTITLEMENTS" "$APP"
codesign --verify --deep --strict --verbose=2 "$APP"

notarize() {
  [ -n "${NOTARY_PROFILE:-}" ] || { echo "NOTARY_PROFILE not set: skipping notarization of $1"; return 0; }
  xcrun notarytool submit "$1" --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple "$2"
}

ZIP=$(mktemp -d)/KillingTheRats.zip
ditto -c -k --keepParent "$APP" "$ZIP"
notarize "$ZIP" "$APP"

# DMG: the app plus an Applications link to drag it onto.
STAGE=$(mktemp -d)
ditto "$APP" "$STAGE/$(basename "$APP")"
ln -s /Applications "$STAGE/Applications"
rm -f "$DMG"
hdiutil create -volname KillingTheRats -srcfolder "$STAGE" -fs HFS+ -format UDZO -ov "$DMG"
codesign --force $TS --sign "$IDENTITY" "$DMG"
notarize "$DMG" "$DMG"
[ -n "${NOTARY_PROFILE:-}" ] && spctl --assess --type open --context context:primary-signature -v "$DMG"
echo "built $DMG"
