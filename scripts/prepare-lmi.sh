#!/usr/bin/env bash
set -euo pipefail

if [[ $# != 1 || $1 == --help ]]; then
    printf 'Usage: bash %s ANDROID_SOURCE_DIRECTORY\n' "$0"
    [[ ${1:-} == --help ]] && exit 0
    exit 2
fi

source_root=$(realpath -e "$1")
builder_root=$(realpath "$(dirname "$0")/..")
inputs="${LMI_INPUTS_DIR:-${source_root}-inputs}"
device="$source_root/device/xiaomi/lmi"
test -f "$source_root/build/envsetup.sh"
mkdir -p "$inputs" "$device"

if [[ $builder_root != "$device" ]]; then
    tar -C "$builder_root" \
        --exclude=.git \
        --exclude=logs \
        --exclude=artifacts \
        --exclude=prebuilt \
        -cf - . | tar -C "$device" -xf -
fi

clone_revision() {
    local url=$1 rev=$2 dest=$3
    if [[ -d $dest/.git ]] && [[ "$(GIT_MASTER=1 git -C "$dest" rev-parse HEAD 2>/dev/null || true)" == "$rev" ]]; then
        return 0
    fi
    rm -rf "$dest"
    GIT_MASTER=1 git init "$dest"
    GIT_MASTER=1 git -C "$dest" remote add origin "$url"
    GIT_MASTER=1 git -C "$dest" fetch --depth=1 origin "$rev"
    GIT_MASTER=1 git -C "$dest" checkout --detach FETCH_HEAD
    test "$(GIT_MASTER=1 git -C "$dest" rev-parse HEAD)" = "$rev"
}

clone_revision https://github.com/OctopusROM/device_xiaomi_lmi.git \
    3c3e3b87aad9f2fcf0d604b104e340c2c69e58c1 "$inputs/lmi"
clone_revision https://github.com/OctopusROM/device_xiaomi_sm8250-common.git \
    4fe792ee4c690c9eaf315ee5ab5ea373012a317f "$inputs/sm8250-common"
clone_revision https://github.com/Nyxal-GH/android_kernel_xiaomi_sm8250.git \
    712e4dee69ed5c4fedad123bf39de4bd0d31394b "$inputs/kernel"

mkdir -p "$device/recovery/root/system/etc/vintf" \
         "$device/recovery/root/vendor/etc/wifi/qca6390" \
         "$device/recovery/root/vendor/firmware/wlan/qca_cld/qca6390"

cp "$source_root/system/core/libprocessgroup/profiles/task_profiles.json" \
    "$device/recovery/root/system/etc/task_profiles.json"
cp "$source_root/system/hwservicemanager/hwservicemanager.xml" \
    "$device/recovery/root/system/etc/vintf/manifest.xml"

cp "$inputs/sm8250-common/rootdir/etc/fstab.qcom" \
    "$device/recovery/root/system/etc/recovery.fstab"
sed -i -E 's/,avb_keys=[^,[:space:]]+//g; s/,avb(=[^,[:space:]]+)?//g; s/,first_stage_mount//g' \
    "$device/recovery/root/system/etc/recovery.fstab"

cp "$inputs/sm8250-common/rootdir/etc/ueventd.qcom.rc" \
    "$device/recovery/root/ueventd.qcom.rc"
cp "$inputs/sm8250-common/rootdir/etc/ueventd.qcom.rc" \
    "$device/recovery/root/vendor/etc/ueventd.rc"
cp "$inputs/sm8250-common/wifi/WCNSS_qcom_cfg.ini" \
    "$device/recovery/root/vendor/etc/wifi/qca6390/WCNSS_qcom_cfg.ini"
cp "$inputs/sm8250-common/wifi/WCNSS_qcom_cfg.ini" \
    "$device/recovery/root/vendor/firmware/wlan/qca_cld/WCNSS_qcom_cfg.ini"
cp "$inputs/sm8250-common/wifi/WCNSS_qcom_cfg.ini" \
    "$device/recovery/root/vendor/firmware/wlan/qca_cld/qca6390/WCNSS_qcom_cfg.ini"

cp "$inputs/sm8250-common/rootdir/etc/init.recovery.qcom.rc" \
    "$device/recovery/root/init.recovery.qcom.rc"
cat >> "$device/recovery/root/init.recovery.qcom.rc" <<'RC'

import /init.recovery.qcom_decrypt.rc
import /init.recovery.wifi.rc

service vendor.qrtr-ns /system/bin/qrtr-ns -f
    class core
    user root
    group root
    disabled
    seclabel u:r:recovery:s0
    setenv LD_LIBRARY_PATH /vendor/lib64:/system/lib64

service cnss-daemon /system/bin/sh /system/bin/aera-wlan-prepare.sh cnss
    class core
    user root
    group root system inet net_admin wifi
    disabled
    seclabel u:r:recovery:s0
    setenv LD_LIBRARY_PATH /vendor/lib64:/system/lib64

service aera-wlan-load /system/bin/sh /system/bin/aera-wlan-prepare.sh load
    class core
    user root
    group root
    disabled
    oneshot
    seclabel u:r:recovery:s0

on early-init
    symlink /vendor/firmware_mnt /firmware
    symlink /vendor/bt_firmware /bt_firmware
    symlink /vendor/dsp /dsp

on init
    setprop prepdecrypt.setpatch true
    start vendor.qrtr-ns
    setprop sys.usb.config adb
    mkdir /dev/fscklogs 0770 root system

on boot
    setprop sys.usb.config adb
    start health-hal-2-1

on fs
    mkdir /mnt/vendor/persist 0755
    mount ext4 /dev/block/bootdevice/by-name/persist /mnt/vendor/persist ro
    mkdir /vendor/firmware_mnt 0755
    mount vfat /dev/block/bootdevice/by-name/modem /vendor/firmware_mnt ro
    write /dev/ipa 1
    chown root system /dev/fscklogs/log
    chmod 0770 /dev/fscklogs/log

on property:twrp.decrypt.done=true
    start aera-wlan-load

on property:sys.aera.cnss.data_ready=1
    start cnss-daemon
    chmod 0222 /sys/devices/platform/soc/b0000000.qcom,cnss-qca6390/fs_ready
    write /sys/devices/platform/soc/b0000000.qcom,cnss-qca6390/fs_ready 1

on property:sys.powerctl=*
    stop cnss-daemon
    rm /data/vendor/wifi/sockets/cnss_user_server
    rm /data/vendor/wifi/sockets/cnss_user_client
RC

cat > "$device/PORT-SOURCES.txt" <<SOURCES
Recovery target: lmi, A-only, boot header 2, recovery partition 134217728 bytes
Decryption target: LineageOS 23.2 / Android 16
Platform: AERA Recovery aera-16.0
Recovery configuration: $(GIT_MASTER=1 git -C "$builder_root" rev-parse HEAD 2>/dev/null || printf 'uncommitted')
ROM device: https://github.com/OctopusROM/device_xiaomi_lmi/commit/3c3e3b87aad9f2fcf0d604b104e340c2c69e58c1
ROM common: https://github.com/OctopusROM/device_xiaomi_sm8250-common/commit/4fe792ee4c690c9eaf315ee5ab5ea373012a317f
Kernel source: https://github.com/Nyxal-GH/android_kernel_xiaomi_sm8250/commit/712e4dee69ed5c4fedad123bf39de4bd0d31394b
Kernel configuration: vendor/kona-perf_defconfig, vendor/debugfs.config, vendor/xiaomi/sm8250-common.config, vendor/xiaomi/lmi.config
Data encryption flags retained from ROM fstab: fileencryption=ice,wrappedkey,keydirectory=/metadata/vold/metadata_encryption
Keymaster version preparation: prepdecrypt.setpatch=true
Wi-Fi: built-in QCA6390 (CONFIG_QCA_CLD_WLAN=y) + qrtr-ns + cnss-daemon + wpa_supplicant
No MIUI 12 recovery donor kernel or blob package is used.
SOURCES

LMI_INPUTS_DIR="$inputs" bash "$builder_root/scripts/stage-lineage-crypto.sh" "$source_root"
LMI_INPUTS_DIR="$inputs" bash "$builder_root/scripts/stage-lmi-wifi.sh" "$source_root"
LMI_INPUTS_DIR="$inputs" bash "$builder_root/scripts/stage-lmi-ipa.sh" "$source_root"
LMI_INPUTS_DIR="$inputs" bash "$builder_root/scripts/stage-lmi-gpu.sh" "$source_root"
