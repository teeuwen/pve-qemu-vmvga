#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Test installing, upgrading and removing the package next to Proxmox's own
# QEMU. Changes /usr/bin/kvm, so only run it in the build container.
# Usage: test-package.sh <package.deb>
set -u; umask 022
export LC_ALL=C DEBIAN_FRONTEND=noninteractive
[ ! -e /usr/bin/pveversion ] || { echo "STOP: this is a Proxmox host, use a container" >&2; exit 1; }
TOP=$(cd "$(dirname "$0")/.." && pwd); . "$TOP/versions.env"
NEW=$(realpath "$1") K=/usr/bin/kvm D=/usr/bin/kvm.distrib BIN=/opt/qemu-vmvga/bin/qemu-system-x86_64 bad=0
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; L=$T/log
check() { if eval "$2" >>"$L" 2>&1; then echo "ok    $1"; else echo "FAIL  $1"; bad=1; fi; }
inst() { apt-get install -y --reinstall --allow-downgrades --no-install-recommends "$@" </dev/null >>"$L" 2>&1; }
link() { [ "$(readlink $K)" = qemu-system-x86_64 ] && [ ! -e $D ] && [ -z "$(dpkg-divert --listpackage $K)" ] && dpkg -V pve-qemu-kvm; }
wrap() { cmp $K "$TOP/wrapper/kvm" && [ "$(readlink $D)" = qemu-system-x86_64 ] && [ "$(dpkg-divert --listpackage $K)" = qemu-vmvga ] && $K --version | grep -F "(pve-qemu-kvm_$PVE_QEMU)"; }
repack() { # <new version>
    rm -rf "$T/r"; dpkg-deb -R "$NEW" "$T/r"; sed -i "s/^Version:.*/Version: $1/" "$T/r/DEBIAN/control"
    dpkg-deb -Znone -b "$T/r" "$T/next.deb" >>"$L"; }

inst "pve-qemu-kvm=$PVE_QEMU"; check "stock QEMU in place" link
inst "$NEW"; check "installs" "dpkg -s qemu-vmvga | grep -q 'ok installed' && dpkg -V qemu-vmvga"
check "wrapper uses the stock QEMU by default" wrap
check "VM list created, empty" "[ -s /etc/qemu-vmvga/vmids ] && ! grep -v '^#' /etc/qemu-vmvga/vmids"
check "right version" "$BIN --version | grep -F 'pve-qemu-kvm_$PVE_QEMU+vmvga${VMVGA#v}'"
check "libraries found" "! LD_LIBRARY_PATH=/opt/qemu-vmvga/lib ldd $BIN | grep 'not found'"
check "vmvga device available" "$BIN -device vmvga,help | grep -q '3d=<bool>'"
for q in machine cpu; do check "same -$q list as the stock QEMU" "diff <($BIN -$q help) <(qemu-system-x86_64 -$q help)"; done
check "starts with the vmvga device" "echo quit | timeout 60 $BIN -accel tcg -machine q35,vmport=on -display none -nodefaults -device vmvga,3d=off -monitor stdio"
echo 105 >>/etc/qemu-vmvga/vmids
inst "pve-qemu-kvm=$PVE_QEMU"; check "wrapper survives a pve-qemu-kvm update" wrap
V=$(dpkg-deb -f "$NEW" Version); repack "$V.1"; inst "$T/next.deb"
check "upgrade keeps the wrapper and VM list" "wrap && grep -qx 105 /etc/qemu-vmvga/vmids && dpkg -s qemu-vmvga | grep -qxF 'Version: $V.1'"
apt-get remove -y qemu-vmvga >>"$L" 2>&1; check "remove restores Proxmox's link, keeps the VM list" "link && grep -qx 105 /etc/qemu-vmvga/vmids"
dpkg -P qemu-vmvga >>"$L" 2>&1; check "purge removes everything" "link && [ ! -e /etc/qemu-vmvga ] && [ ! -e /opt/qemu-vmvga ]"
mkdir -p "$T"/b/{DEBIAN,opt/qemu-vmvga/doc}; echo x >"$T/b/opt/qemu-vmvga/doc/SOURCES"
printf 'Package: blocker\nVersion: 1\nArchitecture: all\nMaintainer: x <x@example.com>\nDescription: x\n' >"$T/b/DEBIAN/control"
dpkg-deb -b "$T/b" "$T/blocker.deb" >>"$L"; dpkg -i "$T/blocker.deb" >>"$L" 2>&1; dpkg -i "$NEW" >>"$L" 2>&1
check "failed install restores Proxmox's link" "! dpkg -s qemu-vmvga | grep -q 'ok installed' && link"
dpkg -P blocker qemu-vmvga >>"$L" 2>&1
[ $bad = 0 ] && echo "all passed" || { echo "--- log"; tail -60 "$L"; }
exit $bad
