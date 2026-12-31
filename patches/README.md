# AERA 16.0 Upstream Patches for `lmi`

These patches are verified with `patch --dry-run --batch --fuzz=0` against the
recorded `AERA-Recovery` `aera-16.0` base revisions:

| Patch | Target repo | Verified base commit | Purpose |
| --- | --- | --- | --- |
| `soong-memory.patch` | `AERA-Recovery/android_build_soong` (`build/soong`) | `6dc77879464584ef3f178cae622134ed0bf19e1e` | Bounds Go GC (`GOGC=25`, `GOMEMLIMIT=10GiB`) for 16 GiB CI runners |
| `aera-user-decryption.patch` | `AERA-Recovery/android_system_vold` (`system/vold`) + `AERA-Recovery/android_bootable_recovery` (`bootable/recovery`) | `991a8f982acee148e333ed6622978fa0f1a35d1f`, `1cabc50919d2587ba986f679f946f52963130fc1` | Unlocks parent-bound work/clone Android profiles (`profile_key_name_decrypt_<id>` / `gatekeeper.profile.key`) after owner user 0 unlocks |

## Applying

From the `AERA_16.0` source root:

```bash
patch --dry-run --batch --fuzz=0 -d build/soong -p1 < device/xiaomi/lmi/patches/soong-memory.patch
patch --batch --fuzz=0 -d build/soong -p1 < device/xiaomi/lmi/patches/soong-memory.patch

patch --dry-run --batch --fuzz=0 -d . -p1 < device/xiaomi/lmi/patches/aera-user-decryption.patch
patch --batch --fuzz=0 -d . -p1 < device/xiaomi/lmi/patches/aera-user-decryption.patch
```
