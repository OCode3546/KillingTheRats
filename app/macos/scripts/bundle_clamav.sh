#!/bin/sh
# Xcode build phase (after "Embed Pods Frameworks"): puts the native helpers
# into KillingTheRats.app.
#
# Debug/Profile: copies hs-agent (core/build), freshclam (Homebrew or
#   CLAMAV_ROOT), the hs-agent LaunchAgent plist and the bundled YARA rules.
#   They keep loading Homebrew's dylibs, which DebugProfile.entitlements allows.
# Release: runs installer/macos/bundle_app.sh, which also copies every
#   non-system dylib into Contents/Frameworks and rewrites install names to
#   @rpath (Phase 9), then signs the nested code with the build's identity.
#
# KTR_AGENT_BIN overrides the hs-agent binary.
set -e

APP="${TARGET_BUILD_DIR}/${WRAPPER_NAME}"
ROOT="$(cd "${PROJECT_DIR}/../.." && pwd)"
IDENTITY="${EXPANDED_CODE_SIGN_IDENTITY:--}"

AGENT="${KTR_AGENT_BIN:-}"
if [ -z "${AGENT}" ]; then
  for c in "${ROOT}/core/build-release/hs-agent" "${ROOT}/core/build/hs-agent"; do
    if [ -x "$c" ]; then AGENT="$c"; break; fi
  done
fi

FRESHCLAM=""
if [ -n "${CLAMAV_ROOT}" ] && [ -x "${CLAMAV_ROOT}/bin/freshclam" ]; then
  FRESHCLAM="${CLAMAV_ROOT}/bin/freshclam"
else
  for p in /opt/homebrew/opt/clamav/bin/freshclam /usr/local/opt/clamav/bin/freshclam; do
    if [ -x "$p" ]; then FRESHCLAM="$p"; break; fi
  done
fi

if [ "${CONFIGURATION}" = "Release" ]; then
  if [ -z "${AGENT}" ] || [ -z "${FRESHCLAM}" ]; then
    echo "error: Release builds need hs-agent (installer/macos/build_release.sh) and freshclam (CLAMAV_ROOT)." >&2
    exit 1
  fi
  "${ROOT}/installer/macos/bundle_app.sh" "${APP}" "${AGENT}" "${FRESHCLAM}"
  # Re-sign what bundle_app.sh changed with this build's identity, deepest first.
  for f in "${APP}"/Contents/Frameworks/*.dylib; do
    [ -f "$f" ] && codesign --force --options runtime --timestamp=none --sign "${IDENTITY}" "$f"
  done
  for f in hs-agent freshclam; do
    codesign --force --options runtime --timestamp=none --sign "${IDENTITY}" \
      --entitlements "${ROOT}/installer/macos/helper.entitlements" "${APP}/Contents/MacOS/$f"
  done
  exit 0
fi

C="${APP}/Contents"
mkdir -p "${C}/Library/LaunchAgents" "${C}/Resources/rules/yara"
cp -f "${PROJECT_DIR}/Runner/LaunchAgents/nl.killingtherats.agent.plist" "${C}/Library/LaunchAgents/"
cp -f "${ROOT}"/rules/yara/*.yar "${ROOT}/rules/yara/MANIFEST.sha256" "${C}/Resources/rules/yara/"

for pair in "hs-agent:${AGENT}" "freshclam:${FRESHCLAM}"; do
  name="${pair%%:*}"
  src="${pair#*:}"
  if [ -z "${src}" ]; then
    echo "warning: ${name} not found; the app falls back to in-process scanning / runtime lookup."
    continue
  fi
  cp -f "${src}" "${C}/MacOS/${name}"
  chmod 755 "${C}/MacOS/${name}"
  # Nested code must be signed before Xcode signs the app.
  codesign --force --sign "${IDENTITY}" --timestamp=none "${C}/MacOS/${name}"
  echo "Bundled ${src} -> ${C}/MacOS/${name}"
done
