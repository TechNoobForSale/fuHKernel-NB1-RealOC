#!/system/bin/sh
# Read-only backup of BOTH boot slots (+ dtbo if present). Writes only to /sdcard/nb1-backup/.
O=/sdcard/nb1-backup; mkdir -p $O
B=""
for d in /dev/block/bootdevice/by-name $(ls -d /dev/block/platform/*/by-name /dev/block/platform/*/*/by-name 2>/dev/null); do
  [ -e "$d/boot_a" ] && { B=$d; break; }
done
[ -z "$B" ] && B=$(dirname $(find /dev/block -name boot_a 2>/dev/null | head -1) 2>/dev/null)
echo "by-name dir: $B" | tee $O/slot.txt
echo "active slot: $(getprop ro.boot.slot_suffix)" | tee -a $O/slot.txt
[ -e "$B/boot_a" ] || { echo "boot_a not found, send me: ls -lR /dev/block | grep -i boot"; exit 1; }
for p in boot_a boot_b dtbo_a dtbo_b; do
  [ -e $B/$p ] && dd if=$B/$p of=$O/$p.img bs=4194304 && echo "saved $p"
done
cd $O && sha256sum *.img | tee SHA256SUMS
ls -l $O
