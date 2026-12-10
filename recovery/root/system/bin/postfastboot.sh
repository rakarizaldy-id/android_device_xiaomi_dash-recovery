#!/system/bin/sh

log=/tmp/dash_postfastboot.log
stage=/tmp/dash-fastbootd-odm
: > "$log"

if ! pidof dash_touch_report >/dev/null 2>&1; then
    if [ ! -f /odm/lib64/libtouchreport.so ] || \
       ! ls /odm/firmware/p10u_nova_*_thp_config.ini >/dev/null 2>&1; then
        [ -f "$stage/lib64/libtouchreport.so" ] || exit 0
        ls "$stage"/firmware/p10u_nova_*_thp_config.ini >/dev/null 2>&1 || exit 0

        if [ -L /odm ]; then
            target=/vendor/odm
        else
            target=/odm
            mkdir -p /odm
            grep -qs " /odm " /proc/mounts || \
                mount -t tmpfs -o mode=0755,nosuid,nodev tmpfs /odm 2>>"$log"
        fi

        mkdir -p "$target/lib64" "$target/firmware"
        cp -p "$stage/lib64/"* "$target/lib64/" 2>>"$log" || true
        cp -p "$stage/firmware/"* "$target/firmware/" 2>>"$log" || true

        chcon u:object_r:vendor_file:s0 "$target" "$target/lib64" "$target/firmware" 2>>"$log" || true
        chcon u:object_r:vendor_file:s0 "$target/lib64/"* "$target/firmware/"* 2>>"$log" || true
    fi

    if [ -w /sys/module/firmware_class/parameters/path ]; then
        echo "/odm/firmware,/vendor/firmware" > /sys/module/firmware_class/parameters/path
    fi
fi

sh /system/bin/fastbootd-touch.sh >>"$log" 2>&1
exit 0
