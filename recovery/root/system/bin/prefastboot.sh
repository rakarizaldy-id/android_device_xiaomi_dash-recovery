#!/system/bin/sh

log=/tmp/dash_prefastboot.log
src=/tmp/dash-fastbootd-odm-src
stage=/tmp/dash-fastbootd-odm
source_root=
mapped_part=
mounted_tmp=0
: > "$log"

cleanup() {
    if [ "$mounted_tmp" = "1" ]; then
        umount "$src" >>"$log" 2>&1 || true
        rmdir "$src" 2>/dev/null || true
        mounted_tmp=0
    fi
    if [ -n "$mapped_part" ]; then
        /system/bin/lptools unmap "$mapped_part" >>"$log" 2>&1 || true
        mapped_part=
    fi
}
trap cleanup EXIT

has_touch_assets() {
    [ -f "$1/lib64/libtouchreport.so" ] || return 1
    ls "$1"/firmware/novatek_nt38771_p10u_fw_*.bin >/dev/null 2>&1 || return 1
    ls "$1"/firmware/p10u_nova_*_thp_config.ini >/dev/null 2>&1 || return 1
    return 0
}

mount_ro_part() {
    mount -t erofs -o ro "$1" "$2" >>"$log" 2>&1 && return 0
    mount -t ext4 -o ro "$1" "$2" >>"$log" 2>&1 && return 0
    mount -t f2fs -o ro "$1" "$2" >>"$log" 2>&1 && return 0
    return 1
}

try_part_source() {
    part="$1"
    mapper="/dev/block/mapper/${part}"

    if [ ! -e "$mapper" ]; then
        if /system/bin/lptools map "$part" >>"$log" 2>&1; then
            mapped_part="$part"
        fi
    fi

    for i in 1 2 3 4 5; do
        [ -e "$mapper" ] && break
        sleep 1
    done
    if [ ! -e "$mapper" ]; then
        cleanup
        return 1
    fi

    rm -rf "$src"
    mkdir -p "$src"
    if ! mount_ro_part "$mapper" "$src"; then
        rmdir "$src" 2>/dev/null || true
        cleanup
        return 1
    fi
    mounted_tmp=1

    if has_touch_assets "$src"; then
        source_root="$src"
        echo "INFO source=$part" >>"$log"
        return 0
    fi

    cleanup
    return 1
}

if has_touch_assets /odm; then
    source_root=/odm
    echo "INFO source=existing_odm" >>"$log"
else
    slot="$(getprop ro.boot.slot_suffix)"
    case "$slot" in
        _a|_b) ;;
        a|b) slot="_$slot" ;;
        *) echo "FAIL invalid_slot=$slot" >>"$log"; exit 0 ;;
    esac

    if ! try_part_source "odm${slot}"; then
        if grep -qs " /vendor " /proc/mounts && has_touch_assets /vendor; then
            source_root=/vendor
            echo "INFO source=mounted_vendor" >>"$log"
        elif ! try_part_source "vendor${slot}"; then
            echo "SKIP no_touch_assets_source" >>"$log"
            exit 0
        fi
    fi
fi

rm -rf "$stage"
mkdir -p "$stage/lib64" "$stage/firmware"

for f in "$source_root"/lib64/libtouchreport*.so "$source_root"/lib64/libtensorflowlite_touch_c.so; do
    [ -f "$f" ] && cp -p "$f" "$stage/lib64/" >>"$log" 2>&1
done

for f in \
    "$source_root"/firmware/*.tflite \
    "$source_root"/firmware/novatek*.bin \
    "$source_root"/firmware/p10u_nova_*_thp_config.ini
do
    [ -f "$f" ] && cp -p "$f" "$stage/firmware/" >>"$log" 2>&1
done

exit 0
