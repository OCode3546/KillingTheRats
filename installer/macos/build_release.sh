#!/bin/sh
# Release build of the C pieces for macOS (Phase 9): a universal (arm64 +
# x86_64) hs-agent linked against a universal ClamAV/OpenSSL/YARA prefix.
#
#   installer/macos/build_clamav_universal.sh       # once; fills $DEPS
#   DEPS=$HOME/ktr-deps installer/macos/build_release.sh
set -eu
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
DEPS=${DEPS:-$ROOT/third_party/universal}
cmake -S "$ROOT/core" -B "$ROOT/core/build-release" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_OSX_ARCHITECTURES="arm64;x86_64" \
  -DCMAKE_OSX_DEPLOYMENT_TARGET=13.0 \
  -DCLAMAV_ROOT="$DEPS" -DOPENSSL_ROOT_DIR="$DEPS" -DYARA_ROOT="$DEPS" \
  -DCMAKE_PREFIX_PATH="$DEPS" -DHS_WITH_YARA=ON \
  -DHS_CORE_BUILD_TESTS=OFF -DHS_WERROR=ON
cmake --build "$ROOT/core/build-release" -j
lipo -info "$ROOT/core/build-release/hs-agent"
