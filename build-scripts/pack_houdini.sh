#!/bin/bash
# Package the EasyDroid AOSP12 houdini image set for UU remote download.
# artifacts/ currently holds the houdini build (just produced).
set -e

ARTIFACTS="$HOME/EasyDroid/artifacts"
RELEASE="$HOME/EasyDroid/release"
OUT="$RELEASE/EasyDroid-aosp12-houdini.tar.xz"

echo "[pack-h] tagging sources with BUILD-INFO"
grep -q "native bridge   : houdini" "$ARTIFACTS/BUILD-INFO.txt" && \
    echo "[pack-h] confirmed: artifacts are the houdini build" || \
    { echo "[pack-h] ERROR: artifacts are NOT the houdini build"; exit 1; }

echo "[pack-h] compressing with xz -T0 -1 ..."
cd "$ARTIFACTS"
tar -cf - kernel-ranchu ramdisk.img system.img vendor.img product.img \
         system_ext.img userdata.img vbmeta.img vendor_boot.img \
         BUILD-INFO.txt SHA256SUMS | xz -T0 -1 > "$OUT"

echo "[pack-h] done:"
ls -la "$OUT" | awk '{print $5, $9}'
echo "[pack-h] PACK_DONE"