#!/bin/bash
# Package both image sets for the GitHub Release.
# xz -T0 -1 is deliberately fast rather than small: the artifacts are already
# mostly incompressible ext4 images, and a 500 MB upload is the real cost.
set -e
REL=/home/buildaosp/release
mkdir -p "$REL"

echo "[pack] libndk"
cd /home/buildaosp/EasyDroid/artifacts
tar -cf - kernel-ranchu ramdisk.img system.img vendor.img product.img \
         system_ext.img userdata.img vbmeta.img vendor_boot.img \
         BUILD-INFO.txt SHA256SUMS | xz -T0 -1 > "$REL/EasyDroid-aosp12-libndk.tar.xz"
ls -la "$REL/EasyDroid-aosp12-libndk.tar.xz" | awk '{print $5, $9}'

echo "[pack] houdini"
cd /home/buildaosp/artifacts-houdini
tar -cf - kernel-ranchu ramdisk.img system.img vendor.img product.img \
         system_ext.img userdata.img vbmeta.img vendor_boot.img \
         BUILD-INFO.txt SHA256SUMS | xz -T0 -1 > "$REL/EasyDroid-aosp12-houdini.tar.xz"
ls -la "$REL/EasyDroid-aosp12-houdini.tar.xz" | awk '{print $5, $9}'

echo "[pack] overall SHA256SUMS"
cd "$REL"
sha256sum *.tar.xz > SHA256SUMS
cat SHA256SUMS
echo "PACK_DONE"