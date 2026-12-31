#!/usr/bin/env bash
set -euo pipefail

if [[ $# != 1 || $1 == --help ]]; then
    printf 'Usage: bash %s ANDROID_SOURCE_DIRECTORY\n' "$0"
    [[ ${1:-} == --help ]] && exit 0
    exit 2
fi

source_root=$(realpath -e "$1")
inputs="${LMI_INPUTS_DIR:-${source_root}-inputs}"
vendor_source="$inputs/vendor-common"
device_root="$source_root/device/xiaomi/lmi/recovery/root"
revision=b4a9f9ab59190887fee4d882ff10a1a3cc7e7712

if [[ ! -d $vendor_source/.git ]] || [[ "$(GIT_MASTER=1 git -C "$vendor_source" rev-parse HEAD 2>/dev/null || true)" != "$revision" ]]; then
    rm -rf "$vendor_source"
    GIT_MASTER=1 git init "$vendor_source"
    GIT_MASTER=1 git -C "$vendor_source" remote add origin \
        https://github.com/TheMuppets/proprietary_vendor_xiaomi_sm8250-common.git
    GIT_MASTER=1 git -C "$vendor_source" sparse-checkout set \
        proprietary/vendor/lib64 \
        proprietary/vendor/bin/cnss-daemon \
        proprietary/vendor/bin/qrtr-ns
    GIT_MASTER=1 git -C "$vendor_source" fetch --filter=blob:none --depth=1 origin "$revision"
    GIT_MASTER=1 git -C "$vendor_source" checkout --detach FETCH_HEAD
fi

mkdir -p "$device_root/system/bin" "$device_root/vendor/bin" "$device_root/vendor/lib64"
cp "$vendor_source/proprietary/vendor/bin/qrtr-ns" "$device_root/system/bin/qrtr-ns"
chmod 755 "$device_root/system/bin/qrtr-ns"
cp "$vendor_source/proprietary/vendor/bin/cnss-daemon" "$device_root/vendor/bin/cnss-daemon"
chmod 755 "$device_root/vendor/bin/cnss-daemon"

queue=(
    "$device_root/system/bin/qrtr-ns"
    "$device_root/vendor/bin/cnss-daemon"
)
staged_libs=()
declare -A copied=()
for ((index = 0; index < ${#queue[@]}; index++)); do
    mapfile -t dependencies < <(LC_ALL=C readelf -d "${queue[index]}" |
        sed -n 's/.*(NEEDED).*\[\(.*\)\].*/\1/p')
    for library in "${dependencies[@]}"; do
        vendor_library="$vendor_source/proprietary/vendor/lib64/$library"
        if [[ -f $vendor_library && -z ${copied[$library]:-} ]]; then
            copied[$library]=1
            cp "$vendor_library" "$device_root/vendor/lib64/"
            queue+=("$device_root/vendor/lib64/$library")
            staged_libs+=("vendor/lib64/$library")
        fi
    done
done

printf 'LineageOS 23.2 Wi-Fi daemons (qrtr-ns, cnss-daemon): https://github.com/TheMuppets/proprietary_vendor_xiaomi_sm8250-common/commit/%s\n' \
    "$revision" >> "$source_root/device/xiaomi/lmi/PORT-SOURCES.txt"
(
    cd "$device_root"
    sha256sum system/bin/qrtr-ns vendor/bin/cnss-daemon "${staged_libs[@]}"
) > "$source_root/device/xiaomi/lmi/WIFI-SHA256SUMS"
