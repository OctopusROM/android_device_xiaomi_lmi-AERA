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
device_dir="$source_root/device/xiaomi/lmi"
device_root="$device_dir/recovery/root"
gpu_prebuilts="$device_dir/gpu/vendor"
revision=b4a9f9ab59190887fee4d882ff10a1a3cc7e7712

if [[ ! -d $gpu_prebuilts ]]; then
    printf 'Missing Kona gralloc/display prebuilts directory: %s\n' "$gpu_prebuilts" >&2
    exit 1
fi

if [[ ! -d $vendor_source/.git ]] || [[ "$(GIT_MASTER=1 git -C "$vendor_source" rev-parse HEAD 2>/dev/null || true)" != "$revision" ]]; then
    rm -rf "$vendor_source"
    GIT_MASTER=1 git init "$vendor_source"
    GIT_MASTER=1 git -C "$vendor_source" remote add origin \
        https://github.com/TheMuppets/proprietary_vendor_xiaomi_sm8250-common.git
    GIT_MASTER=1 git -C "$vendor_source" sparse-checkout set \
        proprietary/vendor/firmware \
        proprietary/vendor/lib64 \
        proprietary/vendor/bin/hw \
        proprietary/vendor/bin/qseecomd \
        proprietary/vendor/bin/cnss-daemon \
        proprietary/vendor/bin/qrtr-ns
    GIT_MASTER=1 git -C "$vendor_source" fetch --filter=blob:none --depth=1 origin "$revision"
    GIT_MASTER=1 git -C "$vendor_source" checkout --detach FETCH_HEAD
    test "$(GIT_MASTER=1 git -C "$vendor_source" rev-parse HEAD)" = "$revision"
else
    GIT_MASTER=1 git -C "$vendor_source" sparse-checkout add \
        proprietary/vendor/firmware \
        proprietary/vendor/lib64
fi

mkdir -p "$device_root/vendor/bin/hw" \
         "$device_root/vendor/firmware" \
         "$device_root/vendor/lib64/egl" \
         "$device_root/vendor/lib64/hw"

staged_gpu=()

adreno_firmware=(
    a650_gmu.bin
    a650_sqe.fw
    a650_zap.b00
    a650_zap.b01
    a650_zap.b02
    a650_zap.elf
    a650_zap.mdt
)
for fw in "${adreno_firmware[@]}"; do
    cp "$vendor_source/proprietary/vendor/firmware/$fw" "$device_root/vendor/firmware/$fw"
    chmod 644 "$device_root/vendor/firmware/$fw"
    staged_gpu+=("vendor/firmware/$fw")
done

adreno_libs=(
    egl/eglSubDriverAndroid.so
    egl/libEGL_adreno.so
    egl/libGLESv2_adreno.so
    libadreno_utils.so
    libgsl.so
    libllvm-glnext.so
)
for lib in "${adreno_libs[@]}"; do
    cp "$vendor_source/proprietary/vendor/lib64/$lib" "$device_root/vendor/lib64/$lib"
    chmod 644 "$device_root/vendor/lib64/$lib"
    staged_gpu+=("vendor/lib64/$lib")
done

while IFS= read -r -d '' rel; do
    src="$gpu_prebuilts/$rel"
    dst="$device_root/vendor/$rel"
    mkdir -p "$(dirname "$dst")"
    cp "$src" "$dst"
    if [[ $rel == bin/* ]]; then
        chmod 755 "$dst"
    else
        chmod 644 "$dst"
    fi
    staged_gpu+=("vendor/$rel")
done < <(cd "$gpu_prebuilts" && find . -type f -printf '%P\0' | LC_ALL=C sort -z)

printf 'LineageOS 23.2 Adreno 650 GPU firmware & EGL/GLES2: https://github.com/TheMuppets/proprietary_vendor_xiaomi_sm8250-common/commit/%s\n' \
    "$revision" >> "$device_dir/PORT-SOURCES.txt"
printf 'Kona display allocator/mapper/libui/libnativewindow prebuilts: gpu/vendor (Android 16 BP4A.251205.006 lmi)\n' \
    >> "$device_dir/PORT-SOURCES.txt"
(
    cd "$device_root"
    sha256sum "${staged_gpu[@]}"
) > "$device_dir/GPU-SHA256SUMS"
