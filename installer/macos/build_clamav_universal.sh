#!/bin/sh
# Builds ClamAV, its dependencies, OpenSSL and YARA from source as universal
# (arm64 + x86_64) dylibs for the release bundle (Phase 9). Takes a while;
# release.yml caches the result.
#
#   DEPS=$HOME/ktr-deps installer/macos/build_clamav_universal.sh
#
# Needs: Xcode command line tools, cmake, rustup (both targets:
# rustup target add aarch64-apple-darwin x86_64-apple-darwin), pkg-config.
set -eu
DEPS=${DEPS:-$(cd "$(dirname "$0")/../.." && pwd)/third_party/universal}
WORK=${WORK:-$(mktemp -d)}
CLAMAV_VERSION=${CLAMAV_VERSION:-1.5.5}  # same as the Windows build (fetch_deps.ps1)
OPENSSL_VERSION=${OPENSSL_VERSION:-3.5.4}
YARA_VERSION=${YARA_VERSION:-4.5.4}
PCRE2_VERSION=${PCRE2_VERSION:-10.45}
JSONC_VERSION=${JSONC_VERSION:-0.18}
export MACOSX_DEPLOYMENT_TARGET=13.0
ARCHS="arm64 x86_64"
mkdir -p "$DEPS" "$WORK"
cd "$WORK"

fetch() { [ -f "$2" ] || curl -fsSL -o "$2" "$1"; }

# OpenSSL: one build per architecture, then lipo.
fetch "https://github.com/openssl/openssl/releases/download/openssl-$OPENSSL_VERSION/openssl-$OPENSSL_VERSION.tar.gz" openssl.tgz
for a in $ARCHS; do
  rm -rf "openssl-$a" && mkdir "openssl-$a" && tar -xzf openssl.tgz -C "openssl-$a" --strip-components=1
  t=darwin64-arm64-cc; [ "$a" = x86_64 ] && t=darwin64-x86_64-cc
  (cd "openssl-$a" && ./Configure "$t" shared no-tests --prefix="$WORK/prefix-$a" --libdir=lib && make -j"$(sysctl -n hw.ncpu)" && make install_sw)
done
mkdir -p "$DEPS/lib" "$DEPS/include"
cp -R "$WORK/prefix-arm64/include/openssl" "$DEPS/include/"
for lib in libcrypto.3.dylib libssl.3.dylib; do
  lipo -create "$WORK/prefix-arm64/lib/$lib" "$WORK/prefix-x86_64/lib/$lib" -output "$DEPS/lib/$lib"
done
ln -sf libcrypto.3.dylib "$DEPS/lib/libcrypto.dylib"
ln -sf libssl.3.dylib "$DEPS/lib/libssl.dylib"
# Each slice still carries its own per-arch install name (…/prefix-arm64/lib/…),
# which everything linked later would copy. Use @rpath names instead;
# install_name_tool edits every slice of a fat file.
for a in $ARCHS; do
  install_name_tool -change "$WORK/prefix-$a/lib/libcrypto.3.dylib" @rpath/libcrypto.3.dylib "$DEPS/lib/libssl.3.dylib"
done
install_name_tool -id @rpath/libcrypto.3.dylib "$DEPS/lib/libcrypto.3.dylib"
install_name_tool -id @rpath/libssl.3.dylib "$DEPS/lib/libssl.3.dylib"

# CMake projects build both architectures in one go.
# CMAKE_POLICY_VERSION_MINIMUM: json-c's apps/ still asks for CMake < 3.5,
# which CMake 4 refuses. Each step is its own command (not `a && b`) so
# `set -e` stops the script at the first failure.
UNIVERSAL="-DCMAKE_OSX_ARCHITECTURES=arm64;x86_64 -DCMAKE_INSTALL_PREFIX=$DEPS -DCMAKE_PREFIX_PATH=$DEPS -DCMAKE_BUILD_TYPE=Release -DCMAKE_POLICY_VERSION_MINIMUM=3.5"
fetch "https://github.com/PCRE2Project/pcre2/releases/download/pcre2-$PCRE2_VERSION/pcre2-$PCRE2_VERSION.tar.gz" pcre2.tgz
rm -rf pcre2 && mkdir pcre2 && tar -xzf pcre2.tgz -C pcre2 --strip-components=1
# shellcheck disable=SC2086
cmake -S pcre2 -B pcre2/build $UNIVERSAL -DBUILD_SHARED_LIBS=ON -DPCRE2_BUILD_TESTS=OFF
cmake --build pcre2/build -j --target install
fetch "https://github.com/json-c/json-c/archive/refs/tags/json-c-$JSONC_VERSION-20240915.tar.gz" jsonc.tgz
rm -rf jsonc && mkdir jsonc && tar -xzf jsonc.tgz -C jsonc --strip-components=1
# shellcheck disable=SC2086
cmake -S jsonc -B jsonc/build $UNIVERSAL -DBUILD_TESTING=OFF -DBUILD_APPS=OFF
cmake --build jsonc/build -j --target install

# ClamAV (needs Rust for both targets; macOS provides zlib, bzip2, libxml2, iconv).
# GitHub rather than clamav.net, whose CDN often refuses scripted downloads.
fetch "https://github.com/Cisco-Talos/clamav/releases/download/clamav-$CLAMAV_VERSION/clamav-$CLAMAV_VERSION.tar.gz" clamav.tgz
rm -rf clamav && mkdir clamav && tar -xzf clamav.tgz -C clamav --strip-components=1
# shellcheck disable=SC2086
cmake -S clamav -B clamav/build $UNIVERSAL \
  -DOPENSSL_ROOT_DIR="$DEPS" -DENABLE_TESTS=OFF -DENABLE_MILTER=OFF -DENABLE_CLAMONACC=OFF \
  -DENABLE_JSON_SHARED=ON -DENABLE_APP=ON -DENABLE_MAN_PAGES=OFF -DDATABASE_DIRECTORY=/tmp \
  -DJSONC_INCLUDE_DIR="$DEPS/include/json-c" -DJSONC_LIBRARY="$DEPS/lib/libjson-c.dylib"  # never Homebrew's arm64-only copy
cmake --build clamav/build -j --target install

# YARA (autotools): per architecture, then lipo.
fetch "https://github.com/VirusTotal/yara/archive/refs/tags/v$YARA_VERSION.tar.gz" yara.tgz
for a in $ARCHS; do
  rm -rf "yara-$a" && mkdir "yara-$a" && tar -xzf yara.tgz -C "yara-$a" --strip-components=1
  host=aarch64-apple-darwin; [ "$a" = x86_64 ] && host=x86_64-apple-darwin
  (cd "yara-$a" && ./bootstrap.sh && CFLAGS="-arch $a -I$DEPS/include" LDFLAGS="-arch $a -L$DEPS/lib" \
    ./configure --host="$host" --prefix="$WORK/yara-prefix-$a" --disable-static --without-crypto && make -j && make install)
done
cp -R "$WORK/yara-prefix-arm64/include/"* "$DEPS/include/"
# The versioned name (libyara.N.dylib) changes between YARA releases.
ylib=$(cd "$WORK/yara-prefix-arm64/lib" && ls | grep -E '^libyara\.[0-9]+\.dylib$' | head -n 1)
[ -n "$ylib" ] || { echo "no versioned libyara dylib in $WORK/yara-prefix-arm64/lib" >&2; exit 1; }
lipo -create "$WORK/yara-prefix-arm64/lib/$ylib" "$WORK/yara-prefix-x86_64/lib/$ylib" -output "$DEPS/lib/$ylib"
install_name_tool -id "@rpath/$ylib" "$DEPS/lib/$ylib"
ln -sf "$ylib" "$DEPS/lib/libyara.dylib"

# Every library and tool must contain both architectures, and no slice may
# point into $WORK (a temporary folder that is gone after this script).
for f in "$DEPS"/lib/*.dylib "$DEPS"/bin/freshclam; do
  [ -L "$f" ] && continue
  for a in $ARCHS; do  # one arch per -verify_arch: newer lipo rejects a list
    lipo "$f" -verify_arch "$a" || { echo "not universal: $f ($(lipo -archs "$f"))" >&2; exit 1; }
  done
  if otool -arch all -L "$f" | grep -F "$WORK"; then
    echo "points into the build folder: $f" >&2; exit 1
  fi
  echo "universal: $f"
done
