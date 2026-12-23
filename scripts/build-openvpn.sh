#!/bin/bash
#
# Builds app/res/openvpn: one static ARM program that needs nothing from the TV,
# so that it runs whatever libraries a webOS version ships.
#
# Needs: git make perl autoconf automake libtool pkg-config, and Zig as the
# cross-compiler (pip install ziglang). Takes a few minutes.
#
# SPDX-License-Identifier: GPL-3.0-or-later
set -e

OPENVPN=v2.6.24
OPENSSL=openssl-3.5.10
LZ4=v1.10.0
CAPNG=v0.8.5

ROOT=$(cd "$(dirname "$0")/.." && pwd)
W=${BUILD_DIR:-$ROOT/build}
OUT=$W/out
JOBS=$(nproc)
mkdir -p "$W/bin" "$OUT"

# Zig as a gcc-like toolchain: 32-bit ARMv7, with musl as a static C library
TARGET='-target arm-linux-musleabihf -mcpu=cortex_a9'
printf '#!/bin/sh\nexec python3 -m ziglang cc %s "$@"\n' "$TARGET" > "$W/bin/arm-cc"
for tool in ar ranlib; do printf '#!/bin/sh\nexec python3 -m ziglang %s "$@"\n' $tool > "$W/bin/arm-$tool"; done
chmod +x "$W"/bin/*
export PATH=$W/bin:$PATH CC=arm-cc AR=arm-ar RANLIB=arm-ranlib
export CFLAGS='-Os -ffunction-sections -fdata-sections -Wno-date-time'

fetch() {   # fetch NAME URL TAG
  [ -d "$W/$1" ] || git -c advice.detachedHead=false clone -q --depth 1 -b "$3" "$2" "$W/$1"
}
fetch openssl https://github.com/openssl/openssl "$OPENSSL"
fetch lz4 https://github.com/lz4/lz4 "$LZ4"
fetch libcap-ng https://github.com/stevegrubb/libcap-ng "$CAPNG"
fetch openvpn https://github.com/OpenVPN/openvpn "$OPENVPN"

echo "OpenSSL"
cd "$W/openssl"
# An openssldir that does not exist: never read the TV's own OpenSSL settings
./Configure linux-armv4 no-shared no-dso no-module no-engine no-tests no-apps no-docs \
  no-async no-quic --prefix="$OUT" --libdir=lib --openssldir=/nonexistent > configure.log
make -j"$JOBS" build_libs > make.log 2>&1
make install_dev > install.log 2>&1

echo "LZ4"
make -C "$W/lz4/lib" liblz4.a > "$W/lz4/make.log" 2>&1
cp "$W/lz4/lib/liblz4.a" "$OUT/lib/"; cp "$W/lz4/lib/lz4.h" "$OUT/include/"

echo "libcap-ng"
cd "$W/libcap-ng"
touch NEWS
autoreconf -fi > autoreconf.log 2>&1
./configure --host=arm-linux --prefix="$OUT" --disable-shared --enable-static --without-python --without-python3 > configure.log 2>&1
make -C src -j"$JOBS" libcap-ng.la > make.log 2>&1
cp src/.libs/libcap-ng.a "$OUT/lib/"; cp src/cap-ng.h "$OUT/include/"

echo "OpenVPN"
cd "$W/openvpn"
autoreconf -fi > autoreconf.log 2>&1
./configure --host=arm-linux --disable-shared --enable-static --disable-plugins --disable-dco \
  --disable-lzo --disable-unit-tests \
  OPENSSL_CFLAGS="-I$OUT/include" OPENSSL_LIBS="-L$OUT/lib -lssl -lcrypto" \
  LZ4_CFLAGS="-I$OUT/include" LZ4_LIBS="-L$OUT/lib -llz4" \
  LIBCAPNG_CFLAGS="-I$OUT/include" LIBCAPNG_LIBS="-L$OUT/lib -lcap-ng" \
  LDFLAGS="-static -s -Wl,--gc-sections" > configure.log 2>&1
make config-version.h > make.log 2>&1
make -j"$JOBS" -C include >> make.log 2>&1
make -j"$JOBS" -C src >> make.log 2>&1

cp src/openvpn/openvpn "$ROOT/app/res/openvpn"
chmod 755 "$ROOT/app/res/openvpn"
echo "Built app/res/openvpn"
sha256sum "$ROOT/app/res/openvpn"
