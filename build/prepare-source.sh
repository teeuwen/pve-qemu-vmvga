#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Get Proxmox's QEMU source, add vmvga and configure it.
set -euo pipefail
umask 022
export LC_ALL=C.UTF-8 DEBIAN_FRONTEND=noninteractive
TOP=$(cd "$(dirname "$0")/.." && pwd)
. "$TOP/versions.env"
BUILD=${BUILD:-/build}
quiet() { "$@" </dev/null >"$BUILD/step.log" 2>&1 || { tail -40 "$BUILD/step.log" >&2; echo "STOP: '$*' failed" >&2; exit 1; }; }

# Proxmox doesn't tag its QEMU source, but the signed package contains the
# exact commit it was built from.
cd "$BUILD/dl"
quiet apt-get download "pve-qemu-kvm=$PVE_QEMU"
COMMIT=$(dpkg-deb --fsys-tarfile "pve-qemu-kvm_${PVE_QEMU}_amd64.deb" |
    tar xO ./usr/share/doc/pve-qemu-kvm/SOURCE | sed -n 's/^git checkout //p')
[[ $COMMIT =~ ^[0-9a-f]{40}$ ]] || { echo "STOP: no source commit in the package" >&2; exit 1; }

cd "$BUILD/pve-qemu"
git cat-file -e "$COMMIT^{commit}" 2>/dev/null || git fetch -q origin
git checkout -q "$COMMIT"
V=$(dpkg-parsechangelog -S Version)
[ "$V" = "$PVE_QEMU" ] || { echo "STOP: commit $COMMIT is version $V, not $PVE_QEMU" >&2; exit 1; }
quiet apt-get build-dep -y --no-install-recommends ./
quiet git submodule update --init --depth 1 qemu
(cd qemu && quiet meson subprojects download)
quiet make BUILDDIR=src-vmvga src-vmvga
cd src-vmvga
QUILT_PATCHES=debian/patches quiet quilt push -a

# vmvga replaces these two files completely. If QEMU or Proxmox changed them,
# those changes would be lost without notice, so stop here.
sha256sum -c --quiet <<'S' || { echo "STOP: QEMU changed a file that vmvga replaces. Check that vmvga has the same change, then update the checksum in prepare-source.sh." >&2; exit 1; }
57f631ab9c0b1a7bad0c4451d768b4816517d6385941cc21d8c7d52cb47fd441  hw/display/vmware_vga.c
df937ed07a68f476014766aadb552244a5202995666f6256010e0b76a6ddebdd  hw/i386/vmport.c
S

cd "$BUILD/qemu-vmvga"
git cat-file -e "$VMVGA_COMMIT^{commit}" 2>/dev/null || git fetch -q --tags origin
[ "$(git rev-parse "$VMVGA^{commit}")" = "$VMVGA_COMMIT" ] || { echo "STOP: tag $VMVGA is not commit $VMVGA_COMMIT" >&2; exit 1; }
git checkout -q -f "$VMVGA_COMMIT"
git apply "$TOP/patches/vmvga.patch"
cp -r hw/. "$BUILD/pve-qemu/src-vmvga/hw/"
cd "$BUILD/pve-qemu/src-vmvga"
quiet "$TOP/build/configure-vmvga.sh"
echo "Prepared pve-qemu $PVE_QEMU ($COMMIT) with vmvga $VMVGA"
