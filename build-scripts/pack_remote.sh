#!/bin/bash
# Package the EasyDroid AOSP12 libndk image set for UU remote download.
# Run inside a tmux session so it survives SSH drops.
set -e

ARTIFACTS="$HOME/EasyDroid/artifacts"
RELEASE="$HOME/EasyDroid/release/libndk"

mkdir -p "$RELEASE"
echo "[pack] staging files"
for f in kernel-ranchu ramdisk.img system.img vendor.img product.img \
         system_ext.img userdata.img vbmeta.img vendor_boot.img \
         BUILD-INFO.txt SHA256SUMS; do
    if [ -f "$ARTIFACTS/$f" ]; then
        cp -f "$ARTIFACTS/$f" "$RELEASE/"
    else
        echo "[pack] WARNING: missing $f"
    fi
done

echo "[pack] staging done:"
ls -la "$RELEASE" | awk '{print $5, $9}'

echo "[pack] compressing with xz -T0 -1 ..."
cd "$HOME/EasyDroid/release"
tar -C libndk -cf - . | xz -T0 -1 > EasyDroid-aosp12-libndk.tar.xz

echo "[pack] done:"
ls -la "$HOME/EasyDroid/release/EasyDroid-aosp12-libndk.tar.xz" | awk '{print $5, $9}'
echo "[pack] PACK_DONE"