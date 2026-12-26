# vmvga.patch

Fixes for vmvga v1.03 from [svga-vgpu](https://github.com/BirchWoodGod/svga-vgpu) at commit `a44d220cb476b6f6bec2d7526a7eb949b91cd88c` ([MIT](LICENSE)).

| Patch | Included | What it does |
|---|---|---|
| 0001, 0002 | yes | Direct3D 9: ATI1/ATI2 compressed textures |
| 0003 | yes | adds the `surface_mb` option; the default stays 512 MiB |
| 0004 | yes | Direct3D 9: instanced geometry was dropped |
| 0005, 0006 | yes | Direct3D 9: volume textures |
| 0007 | yes | Direct3D 9: sRGB writes |
| 0008 | no | only for debugging |
| 0009 | yes | the limit for shader memory was too low |
| 0010 | yes | faster clears; 0016 needs it |
| 0011 | yes | QEMU crash when the console reads freed screen memory |
| 0012–0015, 0017 | no | only for the Windows 10 and 11 drivers |
| 0016 | yes | Direct3D 9: clearing float render targets |

Don't apply the chosen patches one by one: without 0008, part of 0010 silently ends up in the wrong function. This file was made by applying all 17 and then reversing the ones that aren't included.

If a new vmvga version already contains some of these fixes, the build stops because the patch no longer fits. Make the patch again from the fixes that are still missing.
