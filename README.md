# vmvga for Proxmox VE

GPU-accelerated graphics for Windows VMs on Proxmox VE, without passing through a whole graphics card.

This project builds Proxmox's own QEMU with [vmvga](https://github.com/qemus/qemu-vmvga), an improved VMware SVGA graphics card with 2D and 3D acceleration. Direct3D commands from the VM run on the host's GPU through [DXVK](https://github.com/doitsujin/dxvk) and Vulkan. Several VMs can share one GPU with the host.

It installs next to the normal `pve-qemu-kvm` package and doesn't replace it. Only the VMs you choose use it; all others keep running on Proxmox's own QEMU. Removing the package puts everything back.

> [!WARNING]
> This is an unofficial project, not supported by Proxmox. QEMU runs as root on the host, and vmvga processes graphics data from the VM in a large amount of extra code. Only use it for VMs you trust.

## Requirements

- Proxmox VE 9 on amd64
- A host GPU with a Vulkan driver, available as `/dev/dri/renderD*`. A GPU that's passed through to a VM doesn't count.
- A Windows guest with VMware's SVGA display driver

| Tested | |
|---|---|
| Guest | Windows 7 x64 with Aero |
| Host GPU | Intel HD 630 |

Other Windows versions with a VMware SVGA driver and other GPUs may work, but haven't been tested.

## Install

1. Allow the VMware driver to reach QEMU. Without this setting there is no 3D. It applies to all VMs on the host.

   ```bash
   echo "options kvm enable_vmware_backdoor=Y" > /etc/modprobe.d/qemu-vmvga.conf
   ```

   Restart the host. This must show `Y`:

   ```bash
   cat /sys/module/kvm/parameters/enable_vmware_backdoor
   ```

2. Download the `.deb` from the [latest release](../../releases/latest) to the host and install it:

   ```bash
   apt install ./qemu-vmvga_*_amd64.deb
   ```

Nothing changes for your VMs until you add one.

## Use it for a VM

1. Shut down the VM and make a backup.
2. Set its display to **VMware compatible**, in the web interface or with:

   ```bash
   qm set <ID> --vga vmware
   ```

3. Add its ID to the list:

   ```bash
   echo <ID> >> /etc/qemu-vmvga/vmids
   ```

4. Start the VM as usual, for example with the Start button.
5. Install the SVGA driver from VMware Tools in Windows. You only need that driver, not the rest of VMware Tools.

The VM needs no `args:` line. To stop using vmvga, shut down the VM and remove its ID from the list.

**Windows 7:** first install SP1 and update KB4474419, which Windows needs to accept the driver's signature. VMware Tools 11.3.5 works. For Aero, run `winsat formal`, restart, and choose an Aero theme.

## Settings

| File | Contents |
|---|---|
| `/etc/qemu-vmvga/vmids` | One VM ID per line. `#` starts a comment. |
| `/etc/qemu-vmvga/config` | Optional. Limits vmvga to one Vulkan driver, for hosts with several GPUs. |

Example for `config`, to use only AMD's driver:

```text
VK_DRIVER_FILES=/usr/share/vulkan/icd.d/radeon_icd.json
```

## Troubleshooting

If something is missing, the VM still starts, but without acceleration. The log shows why:

```bash
journalctl -t qemu-vmvga
```

```bash
journalctl --since -10min | grep VMVGA
```

- **`display type is not vmware`**: set the display as described above.
- **`no GPU in /dev/dri`**: the host has no usable GPU, or its driver isn't loaded.
- **`DXVK initialization failed`**: the GPU's Vulkan driver doesn't work or is too old.

## Update

Releases don't install themselves. On GitHub, choose **Watch → Custom → Releases** to get a message for each new one. Install it like the first time, then shut down and start the VMs that use it. Your settings are kept.

After an update of Proxmox's own `pve-qemu-kvm`, also run the command below. Proxmox remembers the QEMU version by the date of `/usr/bin/kvm`, which this package keeps the same.

```bash
systemctl restart pvedaemon pvestatd
```

## Remove

Shut down the VMs that use vmvga, then run:

```bash
apt remove qemu-vmvga
```

All VMs use Proxmox's QEMU again. `apt purge qemu-vmvga` also deletes the VM list.

## How it works

The package puts its QEMU in `/opt/qemu-vmvga` and moves Proxmox's `/usr/bin/kvm` link to `/usr/bin/kvm.distrib` with `dpkg-divert`. [A small script](wrapper/kvm) takes its place. For VMs on the list, it swaps the `vmware-svga` device for `vmvga` and starts the new QEMU. All other calls go to Proxmox's QEMU unchanged.

## How it's built

GitHub Actions builds and tests every pull request that affects the package or the build. When a change to the package reaches `main`, it becomes a [release](../../releases).

[Renovate](https://docs.renovatebot.com/) opens a pull request when Proxmox's QEMU, vmvga or DXVK has a new version. All versions are in [versions.env](versions.env). For Proxmox's QEMU, the build uses the exact commit named in Proxmox's signed package.

The build stops if a new QEMU version changes a file that vmvga replaces, so fixes can't get lost unnoticed. GitHub can't test 3D, so try an update on one VM before you rely on it. The pull request has the package as a download.

### Build it yourself

You need Docker, about 15 GB of disk space and some patience:

```bash
docker run --rm --platform linux/amd64 -v "$PWD:/src" -w /src debian:trixie bash -c "build/setup-container.sh && build/prepare-source.sh && build/build-package.sh dist && build/test-package.sh dist/*.deb"
```

The package appears in `dist`.

## Credits and licences

The scripts in this repository are licensed under GPL-2.0-or-later, see [LICENSE](LICENSE). The package also contains:

- [QEMU](https://www.qemu.org/) and [Proxmox's version of it](https://git.proxmox.com/?p=pve-qemu.git): GPL-2.0
- [vmvga](https://github.com/qemus/qemu-vmvga): GPL-2.0 or later
- Fixes from [svga-vgpu](https://github.com/BirchWoodGod/svga-vgpu): MIT, see [patches](patches/README.md)
- [DXVK](https://github.com/doitsujin/dxvk): zlib

VMware, Windows and Proxmox are trademarks of their owners. This project isn't affiliated with them.
