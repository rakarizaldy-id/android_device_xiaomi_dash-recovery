<div align="center">

# OrangeFox Recovery · POCO X8 Pro Max (dash)

<br>

[![Device](https://img.shields.io/badge/Device-POCO_X8_Pro_Max-dc2626?style=for-the-badge&logo=xiaomi&logoColor=white)](#)
[![SoC](https://img.shields.io/badge/SoC-Dimensity_9500s-f97316?style=for-the-badge)](#)
[![Platform](https://img.shields.io/badge/Platform-mt6991-0891b2?style=for-the-badge)](#)
[![Version](https://img.shields.io/badge/OrangeFox-R12.0-ea580c?style=for-the-badge)](#)

[![Firmware](https://img.shields.io/badge/Firmware-OS3.0.303.0.WPLIDXM-2563eb?style=flat-square)](#)
[![Android](https://img.shields.io/badge/Android-16+-3ddc84?style=flat-square&logo=android&logoColor=white)](#)
[![VendorBoot](https://img.shields.io/badge/vendor__boot-v4-7c3aed?style=flat-square)](#)
[![Status](https://img.shields.io/badge/Status-Stable-16a34a?style=flat-square)](#)

</div>

## Device Information

| Specification | Value |
| --- | --- |
| Device | POCO X8 Pro Max / Redmi Turbo 5 Max |
| Codename | `dash` |
| SoC | MediaTek Dimensity 9500s |
| Platform | `mt6991` |
| Architecture | ARM64 |
| Partition scheme | Virtual A/B |
| Vendor boot header | v4 |
| Recovery layout | Recovery ramdisk in `vendor_boot` |
| Data filesystem | F2FS |
| Stock OS | Xiaomi HyperOS |

## Feature Status

| Feature | Status | | Feature | Status |
| :--- | :---: | :---: | :--- | :---: |
| Recovery boot | ✅ | | Reboot modes | ✅ |
| Display & touchscreen | ✅ | | FastbootD | ✅ |
| FBE metadata decryption | ✅ | | USB OTG | ✅ |
| Internal storage | ✅ | | Haptics | ✅ |
| MTP / ADB / sideload | ✅ | | Flashlight | ✅ |
| Backup / Restore | ✅ | | Screenshots | ✅ |
| ZIP & image flashing | ✅ | | RGB Indicator | ✅ |

## Repository Structure

- `patches/` — Auditable OrangeFox `fox_14.1` patches for `bootable/recovery`, `vendor/recovery`, `system/vold`, and `build/make`
- `upstream/` — Upstream OrangeFox `14.1` sync diffs (auto-detected if `orangefox_sync.sh --branch 14.1` already applied them)
- `tools/` — Port-layer applier (`apply-dash-14.1-port-layer.sh`), OrangeFox add-on patcher (`patch-dash-fox-addons.py`), and per-slot `vendor_boot` v4 installer patcher (`patch-dash-update-binary.py`)
- `config.fs` — Preserves legacy AOSP `0750 root:shell` permissions on `/sbin/*` in Android 14 recovery ramdisks
- `.github/workflows/build-orangefox.yml` — Self-contained GitHub Actions workflow that builds, verifies (including ARM64 QEMU `magiskboot` carrier tests), and uploads `OrangeFox-R12.0-Unofficial-dash.img`, `OrangeFox-R12.0-Unofficial-dash.zip`, and `SHA256SUMS`

## Which Release File Should I Use?

| Release File | Supported ROMs | How to Flash | Notes |
| --- | --- | --- | --- |
| `OrangeFox-R12.0-Unofficial-dash.zip` | **HyperOS, AOSP / LineageOS / Evolution X, and all Port ROMs** | Flash in custom recovery | **Universal (Recommended).** Patches `vendor_boot_a` and `vendor_boot_b` independently per slot (`magiskboot repack -n`), replacing only the ZSTD-19 recovery ramdisk while keeping each ROM's own `PLATFORM` ramdisk, DTB, `bootconfig`, `fstab`, and kernel modules untouched. |
| `OrangeFox-R12.0-Unofficial-dash.img` | **HyperOS & HyperOS-based Port ROMs** (standard `dash` HyperOS `vendor_boot`) | `fastboot flash vendor_boot_a/b` | Full 64 MiB header-v4 `vendor_boot.img` carrying the proven non-AVB HyperOS `PLATFORM` ramdisk + refreshed AVB hash footer. **Do not** flash over AOSP/LineageOS or Port ROMs with custom `vendor_boot` carriers; use `.zip` instead. |

## Installation

### Option 1: Universal Signed ZIP (Custom Recovery — Recommended)

Works on **HyperOS, AOSP / LineageOS / Evolution X, and Port ROMs**:

1. Boot into your current custom recovery (OrangeFox, TWRP, or Lineage/AOSP recovery).
2. Flash `OrangeFox-R12.0-Unofficial-dash.zip`.
   - If you just flashed a ROM or Port ROM ZIP, flash `OrangeFox-R12.0-Unofficial-dash.zip` right after it before rebooting — both slots are patched independently without overwriting the newly installed slot's `PLATFORM` ramdisk.
3. Reboot to Recovery.

### Option 2: Full `vendor_boot` Image (Fastboot — HyperOS & HyperOS-Based Port ROMs)

Boot to fastboot, check the active slot, and flash `vendor_boot`:

```bash
fastboot getvar current-slot

# Slot A
fastboot flash vendor_boot_a OrangeFox-R12.0-Unofficial-dash.img

# Slot B
fastboot flash vendor_boot_b OrangeFox-R12.0-Unofficial-dash.img

fastboot reboot recovery
```

### Installing on a Port ROM with Custom `vendor_boot` from Fastboot (No Existing Recovery)

1. Temporarily flash `OrangeFox-R12.0-Unofficial-dash.img` via fastboot and boot directly into OrangeFox (`fastboot reboot recovery`).
2. Inside OrangeFox, flash the Port ROM's original `vendor_boot.img` to `Vendor Boot`.
3. **Do not reboot yet** — immediately flash `OrangeFox-R12.0-Unofficial-dash.zip`.
4. Reboot to Recovery (now running OrangeFox on top of the Port ROM's own `vendor_boot` carrier).

## Building

### Option 1: GitHub Actions (Recommended)

Open the **Actions** tab, select **Build OrangeFox Recovery**, and click **Run workflow**.

- Leave `package_from_run_id` empty for a full clean compile from pinned OrangeFox `14.1` sources.
- Optionally override `reference_vendor_boot_url` to repack `.img` onto a custom/Port ROM 64 MiB `vendor_boot.img` carrier.
- Outputs: `OrangeFox-R12.0-<type>-dash.img`, `OrangeFox-R12.0-<type>-dash.zip`, and `SHA256SUMS`.

### Option 2: Local Build (`fox_14.1`)

Clone this repository to `device/xiaomi/dash` inside an OrangeFox `fox_14.1` source tree, apply the Dash port layer, and build either the standalone header-v4 recovery ramdisk fragment or a full `vendor_boot` image:

```bash
# 1. Apply the Dash 14.1 port layer patches
#    (pass --recovery-only when building only the recovery ramdisk fragment)
./device/xiaomi/dash/tools/apply-dash-14.1-port-layer.sh

# 2. Configure environment
source build/envsetup.sh
lunch twrp_dash-ap2a-eng

# 3. Generate /sbin fs_config metadata first (required for narrow recovery targets)
m fs_config_files_system fs_config

# 4a. Build header-v4 recovery ramdisk fragment (no stock vendor_boot required)
m out/target/product/dash/obj/PACKAGING/vendor_ramdisk_fragments_intermediates/recovery.cpio.gz

# 4b. Or build a full vendor_boot image (optional: preserve stock carrier ramdisks)
# export FOX_REFERENCE_VENDOR_BOOT_IMAGE=/path/to/stock_vendor_boot.img
# m vendorbootimage
```

## Credits

- OrangeFox Recovery Project
- TeamWin Recovery Project
- Android Open Source Project

## Disclaimer

This is an unofficial recovery build. Verify the target device, active slot, firmware baseline, and release checksums before flashing.
