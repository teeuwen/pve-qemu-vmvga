#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Configure QEMU with vmvga. Run in the prepared source tree (Proxmox patches
# applied, vmvga hw/ copied over). Options follow pve-qemu's debian/rules,
# except: prefix and data paths in /opt/qemu-vmvga, x86_64 only, no docs.
set -euo pipefail
export LC_ALL=C.UTF-8
. "$(dirname "$0")/../versions.env"
eval "$(dpkg-buildflags --export=sh)"
export CFLAGS="$CFLAGS -Wall"
P=/opt/qemu-vmvga
./configure \
    --disable-download \
    --prefix=$P --datadir=$P/share --libexecdir=$P/libexec \
    --sysconfdir=/etc --localstatedir=/var \
    --with-suffix=kvm \
    --target-list=x86_64-softmmu \
    --with-pkgversion="pve-qemu-kvm_$PVE_QEMU+vmvga${VMVGA#v}" \
    --audio-drv-list=alsa \
    --disable-capstone --disable-gtk --disable-guest-agent \
    --disable-guest-agent-msi --disable-libnfs --disable-libssh \
    --disable-sdl --disable-smartcard --disable-strip --disable-xen \
    --disable-docs \
    --enable-curl --enable-fuse --enable-gnutls --enable-libiscsi \
    --enable-libusb --enable-linux-aio --enable-linux-io-uring \
    --enable-numa --enable-opengl --enable-pa --enable-png --enable-rbd \
    --enable-seccomp --enable-slirp --enable-sndio --enable-spice \
    --enable-usb-redir --enable-virglrenderer --enable-virtfs \
    --enable-xkbcommon --enable-zstd
