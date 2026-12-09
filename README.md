<div align="center">

# OrangeFox Recovery · POCO X8 Pro Max (dash)

<br>

[![Device](https://img.shields.io/badge/Device-POCO_X8_Pro_Max-dc2626?style=for-the-badge&logo=xiaomi&logoColor=white)](#)
[![SoC](https://img.shields.io/badge/SoC-Dimensity_9500s-f97316?style=for-the-badge)](#)
[![Platform](https://img.shields.io/badge/Platform-mt6991-0891b2?style=for-the-badge)](#)
[![Version](https://img.shields.io/badge/OrangeFox-R12.0-ea580c?style=for-the-badge)](#)

[![Firmware](https://img.shields.io/badge/Firmware-OS3.0.303.0.WPLIDXM-2563eb?style=flat-square)](#)
[![Android](https://img.shields.io/badge/Android-16-3ddc84?style=flat-square&logo=android&logoColor=white)](#)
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

## Building

Clone this repository to `device/xiaomi/dash` inside an OrangeFox `fox_14.1` source tree, apply the Dash port layer, and build `vendorbootimage`:

```bash
# 1. Apply the Dash 14.1 port layer patches
./device/xiaomi/dash/tools/apply-dash-14.1-port-layer.sh

# 2. Optional: preserve stock vendor_boot carrier ramdisks
export FOX_REFERENCE_VENDOR_BOOT_IMAGE=/path/to/stock_vendor_boot.img

# 3. Configure environment and build
source build/envsetup.sh
lunch twrp_dash-ap2a-eng
mka vendorbootimage
```

## Installation

Boot to fastboot and check the current slot:

```bash
fastboot getvar current-slot
```

Flash the image to the active `vendor_boot` slot:

```bash
# Slot A
fastboot flash vendor_boot_a OrangeFox-R12.0-Unofficial-dash.img

# Slot B
fastboot flash vendor_boot_b OrangeFox-R12.0-Unofficial-dash.img
```

Then reboot to recovery:

```bash
fastboot reboot recovery
```

## Credits

- OrangeFox Recovery Project
- TeamWin Recovery Project
- Android Open Source Project

## Disclaimer

This is an unofficial recovery build. Verify the target device, active slot, firmware baseline, and release checksums before flashing.
