# POCO F2 Pro / Redmi K30 Pro (`lmi`) Recovery Graphics

`gpu/vendor/` holds the minimal 30-file ARM64 Kona display allocator, mapper,
gralloc, `libui`, and `libnativewindow` prebuilt closure extracted from an
Android 16 (`BP4A.251205.006`) `lmi` build.

The matching proprietary Adreno 650 firmware (`a650_gmu.bin`, `a650_sqe.fw`,
`a650_zap.*`) and Adreno EGL/GLES2/shader-compiler libraries
(`libEGL_adreno.so`, `libGLESv2_adreno.so`, `eglSubDriverAndroid.so`,
`libadreno_utils.so`, `libgsl.so`, `libllvm-glnext.so`) are staged at build time
by `scripts/stage-lmi-gpu.sh` from the pinned
`TheMuppets/proprietary_vendor_xiaomi_sm8250-common` commit, keeping the large
proprietary GPU blobs out of this repository.

`recovery/root/vendor/etc/init/aera-gralloc.rc` starts
`vendor.qti.hardware.display.allocator-service` with the bundled VINTF manifest
fragments and `ro.hardware.egl=adreno` so AERA's zero-copy Adreno/LVGL renderer
runs natively on the 1080x2400 panel before `/data` decryption. If GPU
initialization ever fails, AERA retains its software rendering fallback.
