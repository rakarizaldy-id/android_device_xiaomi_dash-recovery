#!/system/bin/sh

[ "$(getprop ro.orangefox.fastbootd)" = "1" ] && exit 0

(
    log=/tmp/dash_touch_runatboot.log
    src=/tmp/dash-touch-odm-src
    source_root=
    mounted_tmp=0
    : > "$log"

    cleanup_source() {
        if [ "$mounted_tmp" = "1" ]; then
            if ! umount "$src" >>"$log" 2>&1; then
                echo "WARN unmount_touch_source" >>"$log"
            fi
            rmdir "$src" 2>/dev/null || true
            mounted_tmp=0
        fi
    }
    trap cleanup_source EXIT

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

    try_mapper_source() {
        part="$1"
        mapper="/dev/block/mapper/$part"

        for i in 1 2 3 4 5; do
            [ -e "$mapper" ] && break
            sleep 1
        done
        [ -e "$mapper" ] || return 1

        rm -rf "$src"
        mkdir -p "$src"
        if ! mount_ro_part "$mapper" "$src"; then
            rmdir "$src" 2>/dev/null || true
            return 1
        fi
        mounted_tmp=1

        if has_touch_assets "$src"; then
            source_root="$src"
            echo "INFO source=$part" >>"$log"
            return 0
        fi

        echo "INFO source_no_assets=$part" >>"$log"
        cleanup_source
        return 1
    }

    if grep -qs " /odm " /proc/mounts && has_touch_assets /odm; then
        source_root=/odm
        echo "INFO source=mounted_odm" >>"$log"
    else
        slot="$(getprop ro.boot.slot_suffix)"
        case "$slot" in
            _a|_b) ;;
            a|b) slot="_$slot" ;;
            *) echo "SKIP invalid_slot=$slot" >>"$log"; exit 0 ;;
        esac

        if ! try_mapper_source "odm$slot"; then
            if grep -qs " /vendor " /proc/mounts && has_touch_assets /vendor; then
                source_root=/vendor
                echo "INFO source=mounted_vendor" >>"$log"
            elif ! try_mapper_source "vendor$slot"; then
                echo "SKIP no_touch_assets_source" >>"$log"
                exit 0
            fi
        fi
    fi

    if ! mkdir -p /vendor/odm/lib64 /vendor/odm/firmware >>"$log" 2>&1; then
        echo "SKIP stage_target_unavailable" >>"$log"
        cleanup_source
        exit 0
    fi

    for f in "$source_root"/lib64/libtouchreport*.so "$source_root"/lib64/libtensorflowlite_touch_c.so; do
        [ -f "$f" ] && cp -p "$f" /vendor/odm/lib64/ >>"$log" 2>&1
    done

    for f in \
        "$source_root"/firmware/*.tflite \
        "$source_root"/firmware/novatek*.bin \
        "$source_root"/firmware/p10u_nova_*_thp_config.ini
    do
        [ -f "$f" ] && cp -p "$f" /vendor/odm/firmware/ >>"$log" 2>&1
    done

    cleanup_source

    [ -f /odm/lib64/libtouchreport.so ] || {
        echo "SKIP stage_no_touchreport_lib" >>"$log"
        exit 0
    }
    ls /odm/firmware/novatek_nt38771_p10u_fw_*.bin >/dev/null 2>&1 || {
        echo "SKIP stage_no_novatek_fw" >>"$log"
        exit 0
    }
    ls /odm/firmware/p10u_nova_*_thp_config.ini >/dev/null 2>&1 || {
        echo "SKIP stage_no_touch_config" >>"$log"
        exit 0
    }

    chcon u:object_r:vendor_file:s0 /vendor/odm /vendor/odm/lib64 /vendor/odm/firmware 2>>"$log" || true
    chcon u:object_r:vendor_file:s0 /vendor/odm/lib64/* /vendor/odm/firmware/* 2>>"$log" || true

    if [ -w /sys/module/firmware_class/parameters/path ]; then
        echo "/odm/firmware,/vendor/firmware" > /sys/module/firmware_class/parameters/path
    fi

    for i in 1 2 3 4 5 6 7 8 9 10; do
        if [ -e /dev/xiaomi-touch ] && \
           grep -q NVTCapacitiveTouchScreen /proc/bus/input/devices 2>/dev/null; then
            break
        fi
        sleep 1
    done

    [ -e /dev/xiaomi-touch ] || { echo "SKIP no_xiaomi_touch" >>"$log"; exit 0; }
    grep -q NVTCapacitiveTouchScreen /proc/bus/input/devices 2>/dev/null || {
        echo "SKIP no_nvt_input" >>"$log"
        exit 0
    }

    chmod 0666 /dev/xiaomi-touch
    [ -e /sys/class/touch/touch_dev/enable_touch_raw ] && echo 0 > /sys/class/touch/touch_dev/enable_touch_raw

    if ! pidof dash_touch_report >/dev/null 2>&1; then
        export LD_LIBRARY_PATH=/odm/lib64:/vendor/lib64:/vendor/lib64/hw:/system/lib64:/sbin
        /system/bin/dash_touch_report </dev/null >/tmp/dash_touch_report.log 2>&1 &
    fi

    reporter="$(pidof dash_touch_report)"
    if [ -n "$reporter" ]; then
        echo "PASS reporter=$reporter" >>"$log"
    else
        echo "SKIP reporter_not_started" >>"$log"
    fi
) </dev/null >/dev/null 2>&1 &

exit 0
