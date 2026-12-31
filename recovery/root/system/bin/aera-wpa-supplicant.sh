#!/system/bin/sh

attempt=0
while [ ! -e /sys/class/net/wlan0 ] && [ "$attempt" -lt 55 ]; do
    sleep 1
    attempt=$((attempt + 1))
done

[ -e /sys/class/net/wlan0 ] || exit 1

exec /system/bin/wpa_supplicant \
    -Dnl80211 \
    -iwlan0 \
    -O/tmp/recovery/sockets \
    -c/vendor/etc/wifi/wpa_supplicant.conf
