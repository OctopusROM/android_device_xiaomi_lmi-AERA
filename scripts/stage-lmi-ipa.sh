#!/usr/bin/env bash
set -euo pipefail

if [[ $# != 1 || $1 == --help ]]; then
    printf 'Usage: bash %s ANDROID_SOURCE_DIRECTORY\n' "$0"
    [[ ${1:-} == --help ]] && exit 0
    exit 2
fi

source_root=$(realpath -e "$1")
inputs="${LMI_INPUTS_DIR:-${source_root}-inputs}"
vendor_lmi="$inputs/vendor-lmi"
device_root="$source_root/device/xiaomi/lmi/recovery/root"
revision=bfe578af3b2ddcec5428010c862bbcd49401ca21

if [[ ! -d $vendor_lmi/.git ]] || [[ "$(GIT_MASTER=1 git -C "$vendor_lmi" rev-parse HEAD 2>/dev/null || true)" != "$revision" ]]; then
    rm -rf "$vendor_lmi"
    GIT_MASTER=1 git init "$vendor_lmi"
    GIT_MASTER=1 git -C "$vendor_lmi" remote add origin \
        https://github.com/TheMuppets/proprietary_vendor_xiaomi_lmi.git
    GIT_MASTER=1 git -C "$vendor_lmi" sparse-checkout set \
        proprietary/vendor/firmware
    GIT_MASTER=1 git -C "$vendor_lmi" fetch --filter=blob:none --depth=1 origin "$revision"
    GIT_MASTER=1 git -C "$vendor_lmi" checkout --detach FETCH_HEAD
    test "$(GIT_MASTER=1 git -C "$vendor_lmi" rev-parse HEAD)" = "$revision"
fi

mkdir -p "$device_root/vendor/firmware"
ipa_files=(
    ipa_fws.b00
    ipa_fws.b01
    ipa_fws.b02
    ipa_fws.b03
    ipa_fws.b04
    ipa_fws.elf
    ipa_fws.mdt
    ipa_uc.b00
    ipa_uc.b01
    ipa_uc.b02
    ipa_uc.elf
    ipa_uc.mdt
)
staged_ipa=()
for file in "${ipa_files[@]}"; do
    cp "$vendor_lmi/proprietary/vendor/firmware/$file" "$device_root/vendor/firmware/$file"
    chmod 644 "$device_root/vendor/firmware/$file"
    staged_ipa+=("vendor/firmware/$file")
done

printf 'LineageOS 23.2 lmi IPA firmware: https://github.com/TheMuppets/proprietary_vendor_xiaomi_lmi/commit/%s\n' \
    "$revision" >> "$source_root/device/xiaomi/lmi/PORT-SOURCES.txt"
(
    cd "$device_root"
    sha256sum "${staged_ipa[@]}"
) > "$source_root/device/xiaomi/lmi/IPA-SHA256SUMS"
