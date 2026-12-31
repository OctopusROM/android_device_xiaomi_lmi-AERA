# AERA Recovery device tree for Xiaomi POCO F2 Pro / Redmi K30 Pro (`lmi`)

Unofficial Alpha bring-up of **AERA Recovery (`aera-16.0`)** for Xiaomi `lmi`
(Qualcomm SM8250 / `kona`), targeting LineageOS 23.2 (Android 16) encrypted
userdata access with zero MIUI 12 donor kernel or blob reuse.

Ported from the verified OrangeFox `lmi` ROM-tree bring-up
(`OctopusROM/OrangeFox-Recovery-Builder-2024@orangefox-lmi-port`) and aligned
with the official [AERA Developer Wiki](https://aera-recovery.com/wiki/#bringup).

## Hardware & Partition Profile

| Item | Value |
| --- | --- |
| Codename | `lmi` (POCO F2 Pro / Redmi K30 Pro) |
| Platform | Qualcomm SM8250 (`kona`), Adreno 650 |
| Partition layout | A-only (`AB_OTA_UPDATER=false`), dynamic partitions (`super` 9,126,805,504 B) |
| Boot header | Version 2, 4096 B page size, embedded `Image` + `kona*.dtb` + `recovery_dtbo` |
| Recovery partition budget | `134,217,728` bytes (128 MiB raw; AVB footer included) |
| Display & input | 1080 x 2400 @ 440 dpi, pop-up camera (no notch), `/sys/class/backlight/panel0-backlight/brightness` (0..2047), built-in FTS touch (`CONFIG_TOUCHSCREEN_FTS_MI=y`) |
| Encryption | Android 16 FBEv2 + metadata encryption (`fileencryption=ice,wrappedkey,keydirectory=/metadata/vold/metadata_encryption`), QTI Keymaster 4.0 + Gatekeeper 1.0 + QSEECom |
| Wi-Fi | Built-in QCA6390 (`CONFIG_QCA_CLD_WLAN=y`, `CONFIG_CNSS2=y`) + `cnss-daemon` + `qrtr-ns` + `wpa_supplicant` |

## Bring-Up Scope & Current Limitations

Included in this initial bring-up:
- Standalone A-only boot header v2 image with ROM-built kernel, DTB, and `lmi-sm8250-overlay.dtbo`
- LineageOS 23.2 QSEECom / Keymaster 4.0 / Gatekeeper 1.0 decryption + `prepdecrypt.setpatch=true`
- Optional upstream patch (`patches/aera-user-decryption.patch`) adding parent-bound work/clone profile decryption (`Decrypt_Profile`)
- Adaptive AERA LVGL UI geometry (`1080x2400`, status bar 105 px, 48 px corner indents) using AERA's software rendering fallback
- Built-in QCA6390 Wi-Fi init (`init.recovery.wifi.rc`, isolated `/tmp/aera-cnss-sockets` bind-mount, `wpa_supplicant`)
- USB configfs (`a600000.dwc3`) for ADB, MTP, sideload, and `fastbootd`
- A-only linkage of `libboot_control_client` and `android.hardware.boot-V1-ndk` required by AERA `bootable/recovery`

Explicitly deferred / not yet verified on real hardware:
- **Adreno 650 zero-copy GPU acceleration**: LineageOS builds `gralloc.kona.so` and `vendor.qti.hardware.display.allocator-service` from source (`hardware/qcom-caf/sm8250/display`) rather than shipping them in Muppets proprietary blobs. Per AERA bring-up rules, incomplete EGL/gralloc stacks are not bundled; AERA falls back cleanly to software rendering until a matched gralloc/allocator stack is staged and verified on device.
- **Audio, haptics, and mobile data**: Disabled (`AERA_NO_HAPTICS := true`, `AERA_ENABLE_MOBILE_DATA=0`, no audio HAL blobs) until core boot, decryption, flashing, and Wi-Fi are verified on hardware.
- **Hardware validation**: Boot, decryption (PIN/pattern, no-passcode, work/clone profiles), touch, Wi-Fi, fastbootd, and OTA/ZIP flashing require real `lmi` device testing.

## Building in an `AERA_16.0` Source Tree

```bash
# 1. Sync AERA 16.0 manifest
mkdir -p ~/android/AERA_16.0
cd ~/android/AERA_16.0
repo init -u https://github.com/AERA-Recovery/android_manifest.git -b aera-16.0
repo sync -c --force-sync --no-clone-bundle --no-tags -j"$(nproc)"

# 2. Place this repository at device/xiaomi/lmi
git clone -b aera-16.0 <this-repo-url> device/xiaomi/lmi

# 3. Stage pinned ROM fstab/init/ueventd, LineageOS 23.2 crypto & Wi-Fi blobs, and build lmi kernel
bash device/xiaomi/lmi/scripts/prepare-lmi.sh "$PWD"
bash device/xiaomi/lmi/scripts/build-lmi-kernel.sh "$PWD"

# 4. (Optional) Apply Soong memory limit and parent-bound profile decryption patches
patch --batch --fuzz=0 -d build/soong -p1 < device/xiaomi/lmi/patches/soong-memory.patch
patch --batch --fuzz=0 -d . -p1 < device/xiaomi/lmi/patches/aera-user-decryption.patch

# 5. Build in a fresh shell (export AERA_BUILD_DEVICE BEFORE sourcing envsetup.sh)
export AERA_BUILD_DEVICE=lmi
source build/envsetup.sh
lunch twrp_lmi-bp2a-eng
mka adbd recoveryimage
```

Outputs are generated under `out/target/product/lmi/` (`recovery.img` and `AERA-*.zip`).

## Building via GitHub Actions

Run **Actions -> AERA Recovery - Build (lmi) -> Run workflow** on the `aera-16.0` branch.
The workflow syncs `AERA-Recovery/android_manifest`, stages all pinned ROM/crypto/Wi-Fi inputs,
compiles the `lmi` kernel/DTB/DTBO, builds `adbd` + `recoveryimage`, validates boot header v2,
partition size budget, DTB/DTBO overlay application, ramdisk contents, and ELF linkage (`ldcheck`),
and uploads logs and verified recovery artifacts.
