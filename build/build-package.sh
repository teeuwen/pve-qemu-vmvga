#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Compile the prepared source and package it with make-deb.sh.
# Usage: [REVISION=2] build-package.sh [output directory]
set -euo pipefail
umask 022
export LC_ALL=C.UTF-8
TOP=$(cd "$(dirname "$0")/.." && pwd)
. "$TOP/versions.env"
BUILD=${BUILD:-/build} OUT=${1:-${BUILD:-/build}}
SRC=$BUILD/pve-qemu/src-vmvga DXVK_LIB=$BUILD/dxvk/usr/lib P=/opt/qemu-vmvga
VER=$PVE_QEMU+vmvga${VMVGA#v}.${REVISION:-1}
W=$BUILD/package R=$W/root
mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd)

cd "$SRC/build"
ninja -j"${JOBS:-$(nproc)}"
rm -rf "$W"
mkdir -p "$W/debian" "$R$P"/{bin,lib,share,doc}
mkdir "$R/DEBIAN"   # dpkg-shlibdeps needs it to see that the DXVK libraries are our own
DESTDIR=$W/inst ninja install >"$W/install.log"

install -m755 "$W/inst$P/bin/qemu-system-x86_64" "$R$P/bin/"
strip --strip-unneeded "$R$P/bin/qemu-system-x86_64"
cp -a "$W/inst$P/share/kvm" "$R$P/share/"
cp -a "$DXVK_LIB"/libdxvk_{d3d9,d3d11,dxgi}.so.0* "$R$P/lib/"
install -m644 "$SRC/COPYING" "$R$P/doc/COPYING.qemu"
install -m644 "$BUILD/qemu-vmvga/license.md" "$R$P/doc/LICENSE.qemu-vmvga"
install -m644 "$TOP/patches/LICENSE" "$R$P/doc/LICENSE.vmvga-patch"
install -m644 "$TOP/patches/vmvga.patch" "$R$P/doc/"
cat >"$R$P/doc/SOURCES" <<S
https://git.proxmox.com/git/pve-qemu.git  $(git -C "$BUILD/pve-qemu" rev-parse HEAD) ($PVE_QEMU)
https://github.com/qemus/qemu-vmvga       $VMVGA_COMMIT ($VMVGA) with vmvga.patch
https://github.com/doitsujin/dxvk         $DXVK, dxvk-native steamrt-sniper sha256:$DXVK_SHA256
S

# library dependencies, worked out by Debian's own tool
printf 'Source: qemu-vmvga\n\nPackage: qemu-vmvga\nArchitecture: amd64\n' >"$W/debian/control"
cd "$W"
DEPS=$(dpkg-shlibdeps -O -l"$R$P/lib" -e"$R$P/bin/qemu-system-x86_64" \
    $(find "$R$P/lib" -type f -name '*.so*' -printf '-e%p ') 2>"$W/shlibdeps.log" |
    sed 's/^shlibs:Depends=//') || { cat "$W/shlibdeps.log" >&2; exit 1; }
"$TOP/build/make-deb.sh" "$R" "$VER" "$DEPS" "$OUT"
