#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Prepare a Debian 13 container for building qemu-vmvga: build tools, sources
# and DXVK, in the versions from versions.env. Run as root.
set -euo pipefail
umask 022
export LC_ALL=C.UTF-8 DEBIAN_FRONTEND=noninteractive
TOP=$(cd "$(dirname "$0")/.." && pwd)
. "$TOP/versions.env"
BUILD=${BUILD:-/build}
KEY=/usr/share/keyrings/qemu-vmvga-proxmox.gpg
KEY_SHA256=136673be77aba35dcce385b28737689ad64fd785a797e57897589aed08db6e45

[ ! -e /usr/bin/pveversion ] || { echo "STOP: this is a Proxmox host, use a container" >&2; exit 1; }
apt-get update
apt-get install -y --no-install-recommends ca-certificates curl
curl -fsSL -o $KEY https://enterprise.proxmox.com/debian/proxmox-archive-keyring-trixie.gpg
echo "$KEY_SHA256  $KEY" | sha256sum -c
cat >/etc/apt/sources.list.d/qemu-vmvga-build.sources <<S
Types: deb
URIs: http://download.proxmox.com/debian/pve
Suites: trixie
Components: pve-no-subscription
Signed-By: $KEY

Types: deb
URIs: http://download.proxmox.com/debian/devel
Suites: trixie
Components: main
Signed-By: $KEY
S
apt-get update
apt-get install -y --no-install-recommends git build-essential devscripts equivs \
    ninja-build fakeroot patchelf quilt

mkdir -p "$BUILD/dl"; cd "$BUILD"
[ -d pve-qemu ] || git clone -q https://git.proxmox.com/git/pve-qemu.git
[ -d qemu-vmvga ] || git clone -q https://github.com/qemus/qemu-vmvga.git
F=dxvk-native-${DXVK#v}-steamrt-sniper.tar.gz
[ -f "dl/$F" ] || curl -fsSL -o "dl/$F" "https://github.com/doitsujin/dxvk/releases/download/$DXVK/$F"
echo "$DXVK_SHA256  dl/$F" | sha256sum -c
rm -rf dxvk; mkdir dxvk
tar xzf "dl/$F" -C dxvk --no-same-owner
[ -e dxvk/usr/lib/libdxvk_d3d9.so.0 ] || { echo "STOP: the DXVK archive has another layout" >&2; exit 1; }
echo "Container is ready"
