#!/usr/bin/env bash
set -euo pipefail

SELF="$(cd "$(dirname "$0")/.." && pwd)"
RECOVERY_ONLY=0
TOP_ARG=""

usage() {
  cat <<'EOF'
Usage: apply-dash-14.1-port-layer.sh [--recovery-only] [FOX_14_1_SOURCE_TREE]

Options:
  --recovery-only  Skip full vendor_boot carrier/non-AVB patches (for
                   vendor_ramdisk_recovery.cpio fragment builds).
  -h, --help       Show this help message.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --recovery-only)
      RECOVERY_ONLY=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    -*)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
    *)
      if [[ -n "$TOP_ARG" ]]; then
        echo "Unexpected extra argument: $1" >&2
        usage >&2
        exit 2
      fi
      TOP_ARG="$1"
      shift
      ;;
  esac
done

if [[ -n "$TOP_ARG" ]]; then
  TOP="$(cd "$TOP_ARG" && pwd)"
elif [[ -d "$SELF/../../../bootable/recovery" ]]; then
  TOP="$(cd "$SELF/../../.." && pwd)"
else
  echo "Cannot locate OrangeFox 14.1 source tree" >&2
  exit 2
fi

for cmd in awk cmp grep install patch python3 sha256sum; do
  command -v "$cmd" >/dev/null 2>&1 || {
    echo "Missing required command: $cmd" >&2
    exit 1
  }
done

ADDON_PATCHER="$SELF/tools/patch-dash-fox-addons.py"
SRC_MAINTAINER="$SELF/recovery/root/twres/images/Default/About/maintainer.png"
EXPECTED_MAINTAINER_SHA="f211156ca6d814b69496a0520d61749a8deba63091f578c0e77dadfdaae91f53"

for req in "$ADDON_PATCHER" "$SRC_MAINTAINER"; do
  [[ -f "$req" ]] || { echo "Missing required file: $req" >&2; exit 2; }
done

for dir in build/make system/update_engine vendor/recovery bootable/recovery system/vold; do
  [[ -d "$TOP/$dir" ]] || { echo "Missing target directory: $TOP/$dir" >&2; exit 2; }
done

MODE="full"
if [[ "$RECOVERY_ONLY" == "1" ]]; then
  MODE="recovery-only"
fi

LAYER_FINGERPRINT="$({
  printf 'mode=%s\n' "$MODE"
  sha256sum \
    "$SELF"/patches/*.patch \
    "$SELF"/upstream/*.diff \
    "$ADDON_PATCHER" \
    "$SRC_MAINTAINER"
} | sha256sum | awk '{print $1}')"

STAMP="$TOP/.dash-port-layer-applied"
if [[ -f "$STAMP" ]]; then
  STAMPED="$(cat "$STAMP")"
  if [[ "$STAMPED" == "${MODE}:${LAYER_FINGERPRINT}" ]]; then
    echo "Dash 14.1 port layer already applied ($MODE)"
    exit 0
  fi
  echo "Source tree already patched with different state: $STAMPED" >&2
  echo "Requested state: ${MODE}:${LAYER_FINGERPRINT}" >&2
  echo "Reset patched repositories before re-applying." >&2
  exit 3
fi

apply_one() {
  local repo_dir="$TOP/$1"
  local rel_patch="$2"
  local patch_file="$SELF/$rel_patch"

  [[ -f "$patch_file" ]] || {
    echo "Missing patch file: $patch_file" >&2
    exit 2
  }

  if patch --dry-run --batch -d "$repo_dir" -p1 < "$patch_file" >/dev/null 2>&1; then
    echo "Applying: $rel_patch"
    patch --forward --batch -d "$repo_dir" -p1 < "$patch_file"
    return 0
  fi

  if patch --dry-run --batch -R -d "$repo_dir" -p1 < "$patch_file" >/dev/null 2>&1; then
    echo "Already applied: $rel_patch"
    return 0
  fi

  echo "Failed to apply patch cleanly: $rel_patch (target: $repo_dir)" >&2
  patch --dry-run --batch -d "$repo_dir" -p1 < "$patch_file" || true
  exit 1
}

# Upstream OrangeFox 14.1 sync diffs (auto-skipped when orangefox_sync.sh already applied them)
if grep -Fq 'Fox_Before_Recovery_Image' "$TOP/build/make/core/Makefile"; then
  echo "Already applied (upstream sync): upstream/patch-manifest-fox_14.1.diff"
else
  apply_one build/make upstream/patch-manifest-fox_14.1.diff
fi

if [[ -f "$TOP/.repo/manifests/remove-minimal.xml" ]]; then
  if ! grep -Fq 'external/gflags' "$TOP/.repo/manifests/remove-minimal.xml"; then
    echo "Already applied (upstream sync): upstream/patch-remove-minimal-fox_14.1.diff"
  else
    apply_one .repo/manifests upstream/patch-remove-minimal-fox_14.1.diff
  fi
fi

if grep -Fq 'ro.dynamic.full_size' "$TOP/system/update_engine/aosp/dynamic_partition_control_android.cc"; then
  echo "Already applied (upstream sync): upstream/patch-update-engine-fox_14.1.diff"
else
  apply_one system/update_engine upstream/patch-update-engine-fox_14.1.diff
fi

if grep -Fq 'android.hardware.weaver-V2-ndk' "$TOP/system/vold/Android.bp"; then
  echo "Already applied (upstream sync): upstream/patch-vold-fox_14.1.diff"
else
  apply_one system/vold upstream/patch-vold-fox_14.1.diff
fi

# Full vendor_boot-only patches (omitted when building recovery ramdisk fragment only)
if [[ "$RECOVERY_ONLY" != "1" ]]; then
  apply_one build/make patches/build-make-vendorboot-nonavb-14.1.patch
  apply_one vendor/recovery patches/vendor-recovery-reference-vendorboot-absolute-path-14.1.patch
fi

# OrangeFox App Manager exact package-name match fix
apply_one vendor/recovery patches/vendor-recovery-fox-list-apps-exact-match-14.1.patch

BOOT_PATCHES=(
  bootable-recovery-native-runtime-14.1.patch
  bootable-recovery-dash-rgb-ring-14.1.patch
  bootable-recovery-dash-runtime-hooks-14.1.patch
  bootable-recovery-dash-usbotg-ui-14.1.patch
  bootable-recovery-dash-persist-splash-14.1.patch
  bootable-recovery-dash-splash-preview-geometry-14.1.patch
  bootable-recovery-dash-removable-wipe-ui-14.1.patch
  bootable-recovery-dash-mount-ui-14.1.patch
  bootable-recovery-dash-select-storage-ui-14.1.patch
  bootable-recovery-dash-part-option-ui-14.1.patch
  bootable-recovery-dash-usbotg-usable-storage-14.1.patch
  bootable-recovery-dash-usbotg-quickaccess-14.1.patch
  bootable-recovery-dash-filemanager-cleanup-14.1.patch
  bootable-recovery-dash-fox-addon-cutout-14.1.patch
  bootable-recovery-dash-aromafm-cutout-14.1.patch
  bootable-recovery-dash-initd-cutout-14.1.patch
  bootable-recovery-dash-32-runtime-14.1.patch
  bootable-recovery-dash-33-native-usbotg-14.1.patch
  bootable-recovery-dash-34-system-cleanup-14.1.patch
  bootable-recovery-dash-35-release-banner-14.1.patch
  bootable-recovery-dash-36-multirom-crypto-fstab-14.1.patch
)
for p in "${BOOT_PATCHES[@]}"; do
  apply_one bootable/recovery "patches/$p"
done

# Dash-specific system/vold native crypto adjustments (cleanly separated from upstream Weaver AIDL V2)
apply_one system/vold patches/system-vold-dash-native-crypto-14.1.patch

# Patch OrangeFox addon packaging for dash
python3 "$ADDON_PATCHER" "$TOP/vendor/recovery"

# Verify and install maintainer photo into OrangeFox theme
ACTUAL_MAINTAINER_SHA="$(sha256sum "$SRC_MAINTAINER" | awk '{print $1}')"
[[ "$ACTUAL_MAINTAINER_SHA" == "$EXPECTED_MAINTAINER_SHA" ]] || {
  echo "Dash maintainer photo SHA mismatch: expected=$EXPECTED_MAINTAINER_SHA actual=$ACTUAL_MAINTAINER_SHA" >&2
  exit 3
}

DST_MAINTAINER="$TOP/bootable/recovery/gui/theme/portrait_hdpi/images/Default/About/maintainer.png"
mkdir -p "$(dirname "$DST_MAINTAINER")"
if ! cmp -s "$SRC_MAINTAINER" "$DST_MAINTAINER"; then
  install -m 0644 "$SRC_MAINTAINER" "$DST_MAINTAINER"
fi

printf '%s\n' "${MODE}:${LAYER_FINGERPRINT}" > "$STAMP"
echo "Dash 14.1 port layer applied ($MODE)"
