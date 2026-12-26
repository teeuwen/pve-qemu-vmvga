#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Package a finished /opt/qemu-vmvga tree together with the wrapper and the
# diversion of /usr/bin/kvm.
# Usage: make-deb.sh <root with opt/qemu-vmvga> <version> <library deps> <output dir>
set -euo pipefail
umask 022
ROOT=$1 VER=$2 DEPS=$3 OUT=$4
TOP=$(cd "$(dirname "$0")/.." && pwd)
R=$(mktemp -d); trap 'rm -rf "$R"' EXIT; chmod 755 "$R"
mkdir -p "$R"/{DEBIAN,opt,usr/bin}
cp -a "$ROOT/opt/qemu-vmvga" "$R/opt/"
install -m755 "$TOP/wrapper/kvm" "$R/usr/bin/kvm"
install -m755 "$TOP"/build/debian/{preinst,postinst,postrm} "$R/DEBIAN/"
cat >"$R/DEBIAN/control" <<C
Package: qemu-vmvga
Version: $VER
Architecture: amd64
Maintainer: qemu-vmvga builds <noreply@github.com>
Section: admin
Priority: optional
Installed-Size: $(du -sk "$R" | cut -f1)
Depends: $DEPS, libvulkan1, mesa-vulkan-drivers, pve-qemu-kvm
Description: Proxmox VE QEMU with the vmvga accelerated graphics card
 Separate QEMU in /opt/qemu-vmvga, plus a wrapper for /usr/bin/kvm that uses
 it for the VMs listed in /etc/qemu-vmvga/vmids. All other VMs keep using
 pve-qemu-kvm. Removing this package restores the original /usr/bin/kvm.
C
chmod -R u+rwX,go+rX,go-w "$R"
dpkg-deb --root-owner-group -Zzstd -b "$R" "$OUT/qemu-vmvga_${VER}_amd64.deb"
