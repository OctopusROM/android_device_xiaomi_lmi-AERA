#!/system/bin/sh

if [ ! -f /vendor/firmware/wlan/qca_cld/wlan_mac.bin ]; then
    if [ -r /mnt/vendor/persist/wlan_mac.bin ]; then
        cp /mnt/vendor/persist/wlan_mac.bin /vendor/firmware/wlan/qca_cld/wlan_mac.bin 2>/dev/null || true
    elif [ -r /vendor/firmware/wlan/qca_cld/qca6390/wlan_mac.bin ]; then
        cp /vendor/firmware/wlan/qca_cld/qca6390/wlan_mac.bin /vendor/firmware/wlan/qca_cld/wlan_mac.bin 2>/dev/null || true
    fi
fi

if [ ! -e /sys/class/net/wlan0 ]; then
    attempt=0
    while [ "$attempt" -lt 30 ]; do
        if [ "$(getprop sys.aera.cnss.data_ready)" = "1" ] &&
           [ "$(getprop init.svc.cnss-daemon)" = "running" ] &&
           [ -S /tmp/aera-cnss-sockets/cnss_user_server ]; then
            break
        fi
        sleep 1
        attempt=$((attempt + 1))
    done

    if [ "$(getprop sys.aera.cnss.data_ready)" != "1" ] ||
       [ "$(getprop init.svc.cnss-daemon)" != "running" ] ||
       [ ! -S /tmp/aera-cnss-sockets/cnss_user_server ]; then
        echo "AERA WLAN: cnss-daemon not ready; refusing /dev/wlan ON" >&2
        exit 1
    fi

    if [ -w /dev/wlan ]; then
        sleep 2
        echo ON > /dev/wlan 2>/dev/null || true
    fi
fi

attempt=0
while [ ! -e /sys/class/net/wlan0 ] && [ "$attempt" -lt 35 ]; do
    sleep 1
    attempt=$((attempt + 1))
done

[ -e /sys/class/net/wlan0 ] || exit 1

exec /system/bin/wpa_supplicant \
    -Dnl80211 \
    -iwlan0 \
    -dd \
    -O/tmp/recovery/sockets \
    -c/vendor/etc/wifi/wpa_supplicant.conf
