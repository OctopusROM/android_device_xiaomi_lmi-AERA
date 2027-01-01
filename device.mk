# Copyright (C) 2026 AERA Recovery Project contributors
# SPDX-License-Identifier: Apache-2.0

LOCAL_PATH := device/xiaomi/lmi

# POCO F2 Pro / Redmi K30 Pro launched on Android 10 (API 29).
BOARD_SHIPPING_API_LEVEL := 29
PRODUCT_SHIPPING_API_LEVEL := 29

# Match native 4 KiB pages on SM8250 / kona.
PRODUCT_CHECK_PREBUILT_MAX_PAGE_SIZE := false

# A-only device with dynamic partitions (no Virtual A/B).
PRODUCT_USE_DYNAMIC_PARTITIONS := true
PRODUCT_VIRTUAL_AB_OTA := false

PRODUCT_SOONG_NAMESPACES += $(LOCAL_PATH)

# Qualcomm recovery decryption helpers, fastbootd, and dynamic partition tools.
PRODUCT_PACKAGES += \
    qcom_decrypt \
    qcom_decrypt_fbe \
    android.hardware.fastboot@1.0-impl-mock \
    fastbootd \
    lpflash \
    lpmake \
    lpunpack \
    libion \
    libcld80211

RECOVERY_LIBRARY_SOURCE_FILES += \
    $(TARGET_OUT_SHARED_LIBRARIES)/libion.so

$(call inherit-product, $(LOCAL_PATH)/aera_lmi.mk)
