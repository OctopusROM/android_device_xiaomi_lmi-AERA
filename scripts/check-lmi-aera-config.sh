#!/usr/bin/env bash
set -euo pipefail

repo_root=$(realpath "${1:-$(dirname "$0")/..}")

required_files=(
    Android.bp
    Android.mk
    AndroidProducts.mk
    BoardConfig.mk
    aera_lmi.mk
    device.mk
    twrp_lmi.mk
    vendorsetup.sh
    system.prop
    recovery/root/init.recovery.usb.rc
    recovery/root/init.recovery.wifi.rc
    recovery/root/system/etc/twrp.flags
    recovery/root/vendor/etc/init/aera-gralloc.rc
    recovery/root/vendor/etc/vintf/manifest.xml
    recovery/root/vendor/etc/vintf/manifest/vendor.qti.hardware.display.allocator-service.xml
    recovery/root/vendor/etc/vintf/manifest/android.hardware.graphics.mapper-impl-qti-display.xml
    recovery/root/vendor/etc/wifi/wpa_supplicant.conf
    recovery/root/system/bin/aera-wlan-prepare.sh
    recovery/root/system/bin/aera-wpa-supplicant.sh
    scripts/stage-lmi-ipa.sh
    scripts/stage-lmi-gpu.sh
    gpu/README.md
    gpu/vendor/bin/hw/vendor.qti.hardware.display.allocator-service
    gpu/vendor/lib64/libnativewindow.so
    gpu/vendor/lib64/libui.so
    patches/soong-memory.patch
    patches/aera-user-decryption.patch
    tools/ldcheck
)
for rel in "${required_files[@]}"; do
    test -s "$repo_root/$rel"
done

for exe in \
    vendorsetup.sh \
    scripts/stage-lmi-ipa.sh \
    scripts/stage-lmi-gpu.sh \
    gpu/vendor/bin/hw/vendor.qti.hardware.display.allocator-service \
    recovery/root/system/bin/aera-wlan-prepare.sh \
    recovery/root/system/bin/aera-wpa-supplicant.sh \
    tools/ldcheck; do
    test -x "$repo_root/$exe"
done

if grep -En '^[[:space:]]*(export[[:space:]]+)?(TW_|TWRP_|OF_|FOX_)[A-Z0-9_]+[[:space:]]*[:+?]?=' \
    "$repo_root/BoardConfig.mk" \
    "$repo_root/aera_lmi.mk" \
    "$repo_root/device.mk" \
    "$repo_root/twrp_lmi.mk" \
    "$repo_root/vendorsetup.sh"; then
    printf 'Legacy TW_/OF_/FOX_ configuration flags found in AERA device tree\n' >&2
    exit 1
fi

grep -qx 'AB_OTA_UPDATER := false' "$repo_root/BoardConfig.mk"
grep -qx 'PRODUCT_VIRTUAL_AB_OTA := false' "$repo_root/device.mk"
grep -qx 'BOARD_BOOT_HEADER_VERSION := 2' "$repo_root/BoardConfig.mk"
grep -qx 'BOARD_RECOVERYIMAGE_PARTITION_SIZE := 134217728' "$repo_root/BoardConfig.mk"
grep -qx 'AERA_INCLUDE_CRYPTO := true' "$repo_root/BoardConfig.mk"
grep -qx 'AERA_UI_ADAPTIVE_RESOLUTION := true' "$repo_root/BoardConfig.mk"
grep -qx 'AERA_SCREEN_H := 2400' "$repo_root/BoardConfig.mk"
grep -qx 'AERA_ENABLE_WLAN := 1' "$repo_root/BoardConfig.mk"
grep -qx 'ro.hardware.egl=adreno' "$repo_root/system.prop"
grep -qx 'sae_pwe=2' "$repo_root/recovery/root/vendor/etc/wifi/wpa_supplicant.conf"
grep -Fq 'start aera-wlan-load' "$repo_root/recovery/root/init.recovery.wifi.rc"
grep -Fq 'android.hardware.boot-V1-ndk' "$repo_root/BoardConfig.mk"
grep -Fq 'libboot_control_client' "$repo_root/BoardConfig.mk"

if grep -Eq 'AERA_AB_DEVICE|AERA_VIRTUAL_AB_DEVICE|AERA_AB_DEVICE_WITH_RECOVERY_PARTITION|BOARD_RAMDISK_USE_LZMA' \
    "$repo_root/BoardConfig.mk" "$repo_root/aera_lmi.mk" "$repo_root/vendorsetup.sh"; then
    printf 'Incompatible A/B or LZMA ramdisk option found for A-only lmi\n' >&2
    exit 1
fi

leaked=$(env -i PATH="$PATH" AERA_BUILD_DEVICE=other bash -c 'source "$1"; env | grep -E "^AERA_" | grep -v "^AERA_BUILD_DEVICE=" || true' _ "$repo_root/vendorsetup.sh")
if [[ -n $leaked ]]; then
    printf 'vendorsetup.sh leaked exports for non-lmi device:\n%s\n' "$leaked" >&2
    exit 1
fi

unset_check=$(env -i PATH="$PATH" bash -c 'source "$1"; env | grep -E "^AERA_" || true' _ "$repo_root/vendorsetup.sh")
if [[ -n $unset_check ]]; then
    printf 'vendorsetup.sh mutated AERA_* when AERA_BUILD_DEVICE was unset:\n%s\n' "$unset_check" >&2
    exit 1
fi

selected=$(env -i PATH="$PATH" AERA_BUILD_DEVICE=lmi bash -c 'source "$1"; printf "%s|%s|%s|%s|%s|%s\n" "${AERA_PRODUCT_PREFIX:-}" "${AERA_BUILD_STATUS:-}" "${AERA_ENABLE_MOBILE_DATA:-}" "${AERA_ENABLE_ROOT_MANAGER:-}" "${AERA_USE_DMSETUP:-}" "${AERA_USE_DMCTL:-}"' _ "$repo_root/vendorsetup.sh")
if [[ $selected != 'AERA|Unofficial|0|0|1|' ]]; then
    printf 'Unexpected vendorsetup.sh exports for lmi: %s\n' "$selected" >&2
    exit 1
fi

if grep -Eq '^[[:space:]]*(export[[:space:]]+)?AERA_USE_DMSETUP[[:space:]]*[:+?]?=[[:space:]]*1' \
    "$repo_root/BoardConfig.mk" "$repo_root/aera_lmi.mk" "$repo_root/vendorsetup.sh" &&
   grep -Eq '^[[:space:]]*(export[[:space:]]+)?AERA_USE_DMCTL[[:space:]]*[:+?]?=[[:space:]]*1' \
    "$repo_root/BoardConfig.mk" "$repo_root/aera_lmi.mk" "$repo_root/vendorsetup.sh"; then
    printf 'AERA_USE_DMSETUP and AERA_USE_DMCTL are mutually exclusive in bootable/recovery/aera_build.mk\n' >&2
    exit 1
fi

while IFS= read -r -d '' sh_file; do
    bash -n "$sh_file"
done < <(find "$repo_root" -maxdepth 5 -name '*.sh' -print0)

printf 'AERA lmi configuration gate passed (%s)\n' "$repo_root"
