#!/usr/bin/env python3
"""Patch upstream OrangeFox update-binary for dash vendor_boot v4 universal installs.

Fixes three concrete issues in vendor/recovery's update-binary for Virtual A/B
vendor_boot ramdisk-only installation across HyperOS, AOSP/LineageOS, and Port ROMs:
1. Check hardware/vendor device properties if a Port ROM spoofs ro.product.device
   (e.g. during BOOTMODE installs), while still rejecting non-dash devices.
2. Do not abort on missing recovery.img when FOX_VENDOR_BOOT_RECOVERY=1 and
   FOX_INSTALLER_VENDOR_BOOT_RAMDISK_INSTALL=1 (ramdisk-only universal ZIP).
3. Patch vendor_boot_a and vendor_boot_b independently per slot using
   `magiskboot repack -n`, with partition size validation and stale AVB tail
   block clearing, so flashing after a Port ROM or AOSP OTA never overwrites
   the inactive slot's PLATFORM/DTB/bootconfig or double-compresses ZSTD.
"""

from pathlib import Path
import sys


HUNK_1_OLD = """# the current device's codename
PRODUCT_DEVICE=$($GETPROP "ro.product.device")"""

HUNK_1_NEW = """# the current device's codename (check vendor/hardware props if a Port ROM spoofs ro.product.device)
PRODUCT_DEVICE=$($GETPROP "ro.product.device")
if [ "$PRODUCT_DEVICE" != "$TARGET_DEVICE" ]; then
   for _dash_prop in ro.product.vendor.device ro.product.odm.device ro.boot.hwname ro.product.vendor.name; do
      _dash_val=$($GETPROP "$_dash_prop")
      if [ "$_dash_val" = "$TARGET_DEVICE" ]; then
         PRODUCT_DEVICE="$_dash_val"
         break
      fi
   done
fi"""

HUNK_2_OLD = """   \t# recovery.img must be in the zip installer
   \tif [ ! -f "recovery.img" ]; then
   \t   abort "- I cannot find the OrangeFox recovery image. Quitting!"
   \tfi"""

HUNK_2_NEW = """   \t# recovery.img is only required for full-image installs (not vendor_boot ramdisk-only mode)
   \tif [ "$FOX_VENDOR_BOOT_RECOVERY" != "1" -o "$FOX_INSTALLER_VENDOR_BOOT_RAMDISK_INSTALL" != "1" ]; then
   \t   if [ ! -f "recovery.img" ]; then
   \t      abort "- I cannot find the OrangeFox recovery image. Quitting!"
   \t   fi
   \tfi"""

HUNK_3_OLD = """\t   # dump the vendor_boot partition and unpack
\t   slot=$($GETPROP "ro.boot.slot_suffix")
\t   ui_print "- Fetching the $target$slot image..."
\t   dd bs=1048576 if=$target$slot of=$name".img" || abort "- I cannot dump the $name$slot image."

\t   # unpack
\t   ui_print "- Unpacking the $target$slot image..."
\t   "$tool" unpack -n $name".img"
\t   # after unpacking, there should be - either: ./ramdisk.cpio (v3 header); or ./vendor_ramdisk_recovery.cpio (v4 header + old magiskboot); or vendor_ramdisk/recovery.cpio (v4 header + magiskboot 28.0 and higher)
\t   if [ -e "./ramdisk.cpio" -o -e "./vendor_ramdisk_recovery.cpio" -o -e "./vendor_ramdisk/recovery.cpio" ]; then
\t\tui_print "- Finished unpacking the $target$slot image."
\t   else
\t\tabort "- I cannot unpack the $name$slot image."
\t   fi

\t   # check for magiskboot v28+ operations
\t   if [ ! -f $F_RAM -a -f "vendor_ramdisk/recovery.cpio" ]; then
\t\tF_RAM="vendor_ramdisk/recovery.cpio"
\t   fi

\t   # replace the vendor_boot ramdisk with our own
\t   cp -f fox_vendor_ramdisk $F_RAM  || abort "- I cannot copy the ramdisk image."

\t   # repack
\t   ui_print "- Repacking the ROM's $name$slot image..."
\t   "$tool" repack $name".img" new_recovery.img || abort "- I cannot repack the $name$slot image."

\t   # flash both slots
\t   for slot in _a _b; do
\t\tui_print "- Installing OrangeFox to $name$slot..."
\t\tPART=$target"$slot"
\t\tblockdev --setrw $PART
\t\tpackage_extract_file "new_recovery.img" "$PART"
\t   done

\t   "$tool" cleanup
\t   rm -f $name".img"
\t   rm -f "new_recovery.img"
\t   mv -f fox_vendor_ramdisk $F_RAM
\t   return"""

HUNK_3_NEW = """\t   # patch each vendor_boot slot independently so each slot keeps its own PLATFORM/DTB/bootconfig
\t   local active_slot=$($GETPROP "ro.boot.slot_suffix")
\t   [ -z "$active_slot" ] && active_slot="_a"
\t   local patched_slots=0
\t   for slot in _a _b; do
\t\tPART=$target"$slot"
\t\tif [ ! -e "$PART" ]; then
\t\t\tcontinue
\t\tfi
\t\t"$tool" cleanup > /dev/null 2>&1
\t\trm -f "$name.img" "new_recovery.img" "ramdisk.cpio" "vendor_ramdisk_recovery.cpio"
\t\trm -rf "vendor_ramdisk"

\t\tui_print "- Fetching the $PART image..."
\t\tdd bs=1048576 if="$PART" of="$name.img" || {
\t\t\t[ "$slot" = "$active_slot" ] && abort "- I cannot dump the $name$slot image."
\t\t\tui_print "- Warning: skipping unreadable inactive slot $name$slot."
\t\t\tcontinue
\t\t}

\t\tui_print "- Unpacking the $PART image..."
\t\t"$tool" unpack -n "$name.img"
\t\tif [ ! -f "./vendor_ramdisk/recovery.cpio" -a ! -f "./vendor_ramdisk_recovery.cpio" -a ! -f "./ramdisk.cpio" ]; then
\t\t\t"$tool" unpack -n --vendor "$name.img" > /dev/null 2>&1
\t\tfi

\t\tlocal slot_ram=""
\t\tif [ -f "./vendor_ramdisk/recovery.cpio" ]; then
\t\t\tslot_ram="vendor_ramdisk/recovery.cpio"
\t\telif [ -f "./vendor_ramdisk_recovery.cpio" ]; then
\t\t\tslot_ram="vendor_ramdisk_recovery.cpio"
\t\telif [ -f "./ramdisk.cpio" ]; then
\t\t\tslot_ram="ramdisk.cpio"
\t\tfi

\t\tif [ -z "$slot_ram" ]; then
\t\t\t"$tool" cleanup > /dev/null 2>&1
\t\t\trm -f "$name.img"
\t\t\t[ "$slot" = "$active_slot" ] && abort "- I cannot unpack the $name$slot image."
\t\t\tui_print "- Warning: inactive slot $name$slot has no unpackable recovery ramdisk; leaving untouched."
\t\t\tcontinue
\t\tfi
\t\tui_print "- Finished unpacking the $PART image ($slot_ram)."

\t\tcp -f fox_vendor_ramdisk "$slot_ram" || abort "- I cannot copy the ramdisk image for $name$slot."

\t\tui_print "- Repacking $name$slot (preserving its own PLATFORM/DTB/bootconfig)..."
\t\t"$tool" repack -n "$name.img" new_recovery.img || abort "- I cannot repack the $name$slot image."

\t\tlocal vb_part_size=$(blockdev --getsize64 "$PART" 2>/dev/null)
\t\tlocal vb_new_size=$(wc -c < new_recovery.img | tr -d ' \\t\\r\\n')
\t\tif [ -n "$vb_part_size" ] && [ "$vb_part_size" -gt 0 ] 2>/dev/null; then
\t\t\tif [ "$vb_new_size" -gt "$vb_part_size" ]; then
\t\t\t\tabort "- Repacked $name$slot ($vb_new_size bytes) exceeds partition size ($vb_part_size bytes)! Quitting."
\t\t\tfi
\t\tfi

\t\tui_print "- Installing OrangeFox to $name$slot..."
\t\tblockdev --setrw "$PART"
\t\tdd bs=4096 if=new_recovery.img of="$PART" || abort "- I cannot flash $name$slot."
\t\tif [ -n "$vb_part_size" ] && [ "$vb_part_size" -ge 4096 ] 2>/dev/null; then
\t\t\tlocal vb_limit=$((vb_part_size - 4096))
\t\t\tif [ "$vb_new_size" -le "$vb_limit" ]; then
\t\t\t\tlocal tail_seek=$((vb_limit / 4096))
\t\t\t\tdd if=/dev/zero of="$PART" bs=4096 seek="$tail_seek" count=1 2>/dev/null || true
\t\t\tfi
\t\tfi
\t\tpatched_slots=$((patched_slots + 1))

\t\t"$tool" cleanup > /dev/null 2>&1
\t\trm -f "$name.img" "new_recovery.img"
\t   done

\t   [ "$patched_slots" -eq 0 ] && abort "- No vendor_boot slots were patched."
\t   mv -f fox_vendor_ramdisk "$F_RAM"
\t   return"""


def apply_patch(path: Path) -> None:
    text = path.read_text(encoding="utf-8")
    for idx, (old, new) in enumerate(
        (
            (HUNK_1_OLD, HUNK_1_NEW),
            (HUNK_2_OLD, HUNK_2_NEW),
            (HUNK_3_OLD, HUNK_3_NEW),
        ),
        start=1,
    ):
        count = text.count(old)
        if count != 1:
            raise SystemExit(
                f"patch-dash-update-binary: hunk {idx} expected 1 match in {path}, found {count}"
            )
        text = text.replace(old, new, 1)
    path.write_text(text, encoding="utf-8", newline="\n")


def main() -> int:
    if len(sys.argv) != 2:
        print(f"Usage: {sys.argv[0]} <path/to/update-binary>", file=sys.stderr)
        return 2
    apply_patch(Path(sys.argv[1]))
    print(f"[dash14] patched update-binary for per-slot vendor_boot v4 & multi-ROM safety: {sys.argv[1]}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
