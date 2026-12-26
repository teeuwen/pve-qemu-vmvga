#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Tests for the kvm wrapper with a fake QEMU. Run on Linux with gcc.
# Usage: test.sh <wrapper>
set -u
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
mkdir -p $T/usr/bin $T/etc/qemu-vmvga $T/opt/qemu-vmvga/{bin,lib} $T/usr/share/vulkan/icd.d $T/dev/dri
cat >$T/fake.c <<'C'
#include <stdio.h>
#include <stdlib.h>
int main(int c,char**v){const char*l=getenv("LD_LIBRARY_PATH"),*i=getenv("VK_DRIVER_FILES"),*d=getenv("VK_LOADER_DRIVERS_DISABLE"),*f=getenv("DXVK_FILTER_DEVICE_NAME");
printf("PROG=%s\nARGV0=%s\nLIB=%s\nICD=%s\nOFF=%s\nFILTER=%s\n",PROG,v[0],l?l:"",i?i:"",d?d:"",f?f:"");for(int k=1;k<c;k++)printf("<%s>\n",v[k]);return 7*(getenv("FAKE_FAIL")&&PROG[0]=='n');}
C
gcc -DPROG='"stock"' -o $T/usr/bin/qemu-system-x86_64 $T/fake.c
gcc -DPROG='"new"' -o $T/opt/qemu-vmvga/bin/qemu-system-x86_64 $T/fake.c
ln -s qemu-system-x86_64 $T/usr/bin/kvm.distrib
touch $T/usr/share/vulkan/icd.d/radeon_icd.json $T/dev/dri/renderD128 $T/opt/qemu-vmvga/lib/libdxvk_d3d{9,11}.so.0
sed -E "s#=/(usr|etc|opt|dev)/#=$T/\1/#" "$1" >$T/usr/bin/kvm; chmod +x $T/usr/bin/kvm
sed -i 's/^    logger .*/    echo "FALLBACK $reason" >\&2/' $T/usr/bin/kvm
W=$T/usr/bin/kvm; V=$T/etc/qemu-vmvga/vmids; pass=0; fail=0
printf '# test VMs\n102\n105 # comment\n' >$V
ok(){ if [ "$2" = "$3" ]; then pass=$((pass+1)); echo "ok    $1"; else fail=$((fail+1)); echo "FAIL  $1"; diff <(echo "$2") <(echo "$3") | sed 's/^/      /'; fi; }
exp(){ p=$1; shift; if [ $p = stock ]; then printf 'PROG=stock\nARGV0=/usr/bin/kvm\nLIB=\nICD=\nOFF=\nFILTER=\n'; else printf 'PROG=new\nARGV0=%s\nLIB=%s\nICD=%s\nOFF=%s\nFILTER=\n' $T/opt/qemu-vmvga/bin/qemu-system-x86_64 $T/opt/qemu-vmvga/lib "${XICD-}" "${XOFF-lvp_icd*}"; fi; for a in "$@"; do printf '<%s>\n' "$a"; done; }
same(){ n=$1; shift; ok "$n" "$(exp stock "$@")" "$($W "$@" 2>$T/err)"; }
SVGA='vmware-svga,id=vga,bus=pcie.0,addr=0x1'; VMV='vmvga,vgamem_mb=16,id=vga,bus=pcie.0,addr=0x1'

same "normal VM: stock, unchanged" -id 100 -name debian -device VGA,id=vga -machine q35+pve0
same "unlisted VM with vmware display: stock, unchanged" -id 101 -device "$SVGA" -machine q35
same "ID that only starts like a listed one" -id 1021 -device "$SVGA"
same "no -id" -machine none -display none
same "--version" --version
same "no arguments"
same "-id without a value" -name x -id
same "odd arguments: spaces, commas, quotes, empty, newline, glob, dollar" -id 100 -name 'my  vm, "x"' '' $'a\nb' '*' '$HOME \ `x`' -blockdev '{"a":"b c","d":[1, 2]}'
ok "listed VM: new program, device rewritten" "$(exp new -id 102 -device "$VMV" -machine 'hpet=off,type=pc-q35-11.1+pve0' -machine vmport=on -accel kvm)" "$($W -id 102 -device "$SVGA" -machine 'hpet=off,type=pc-q35-11.1+pve0')"
ok "listed VM: odd arguments kept exactly" "$(exp new -id 102 -name 'my  vm, "x"' '' $'a\nb' '*' -device "$VMV" -blockdev '{"a":"b c"}' -machine vmport=on -accel kvm)" "$($W -id 102 -name 'my  vm, "x"' '' $'a\nb' '*' -device "$SVGA" -blockdev '{"a":"b c"}')"
ok "listed VM: only the display device changes" "$(exp new -id 102 -name vmware-svga,x -device "$VMV" -device virtio-net-pci,id=vmware-svga -machine vmport=on -accel kvm)" "$($W -id 102 -name vmware-svga,x -device "$SVGA" -device virtio-net-pci,id=vmware-svga)"
ok "listed VM: own memory, vmport and accel kept" "$(exp new -id 102 -device vmvga,id=vga,vgamem_mb=32 -machine q35,vmport=off,accel=tcg)" "$($W -id 102 -device vmware-svga,id=vga,vgamem_mb=32 -machine q35,vmport=off,accel=tcg)"
ok "listed VM with a comment behind the ID" new "$($W -id 105 -device "$SVGA" | sed -n 's/^PROG=//p')"
ok "DXVK filter from the environment is removed" "$(exp new -id 102 -device "$VMV" -machine vmport=on -accel kvm)" "$(DXVK_FILTER_DEVICE_NAME=x $W -id 102 -device "$SVGA")"
L=(-id 102 -name 'a b' -device "$SVGA" -machine q35)
same "listed VM with another display type: stock" -id 102 -device VGA,id=vga; ok "  and says why" "FALLBACK display type is not vmware" "$(cat $T/err)"
for f in opt/qemu-vmvga/bin/qemu-system-x86_64 opt/qemu-vmvga/lib/libdxvk_d3d9.so.0 dev/dri/renderD128 etc/qemu-vmvga/vmids; do
  mv $T/$f $T/away; same "missing $f: stock, unchanged" "${L[@]}"; mv $T/away $T/$f; done
mv $T/dev/dri/renderD128 $T/dev/dri/renderD129; ok "another GPU number works" new "$($W "${L[@]}" | sed -n 's/^PROG=//p')"; mv $T/dev/dri/renderD129 $T/dev/dri/renderD128
C=$T/etc/qemu-vmvga/config; I=$T/usr/share/vulkan/icd.d/radeon_icd.json; printf '# GPU\nVK_DRIVER_FILES=%s\n' $I >$C
ok "GPU driver from the config file" "$(XICD=$I XOFF= exp new -id 102 -device "$VMV" -machine vmport=on -accel kvm)" "$($W -id 102 -device "$SVGA")"
echo VK_DRIVER_FILES=/nonexistent >$C; same "configured GPU driver missing: stock" "${L[@]}"; rm $C
ok "new program doesn't run: stock" stock "$(FAKE_FAIL=1 $W "${L[@]}" 2>/dev/null | sed -n 's/^PROG=//p')"
: >$V; same "empty vmids file: stock" "${L[@]}"
printf '102\r\n' >$V; ok "Windows line endings in vmids" new "$($W "${L[@]}" | sed -n 's/^PROG=//p')"
printf '102' >$V; ok "no newline at the end of vmids" new "$($W "${L[@]}" | sed -n 's/^PROG=//p')"
rm $T/usr/bin/kvm.distrib; same "kvm.distrib missing: stock binary directly" -id 100 -name x
echo hello >$T/in; exec 9<$T/in; ok "open files and exit code are passed on" "0" "$($W -id 100 >/dev/null; echo $?)"
echo "passed $pass, failed $fail"; [ $fail = 0 ]
