#!/bin/bash
set -e
A=/home/buildaosp/easydroid-aosp
P=$A/out/target/product/easydroid_x86_64
H=/home/buildaosp/artifacts-houdini
REL=/home/buildaosp/release

echo "[1/3] collect houdini artifacts"
rm -rf "$H" && mkdir -p "$H"
for f in kernel-ranchu ramdisk.img system.img vendor.img product.img \
         system_ext.img userdata.img vbmeta.img vendor_boot.img; do
  cp "$P/$f" "$H/"
done
cat > "$H/BUILD-INFO.txt" <<EOF
EasyDroid AOSP 12 image set
aosp tag        : android-12.0.0_r34
product         : easydroid_x86_64-userdebug
native bridge   : houdini
32-bit ARM      : false
built at        : $(date -u +%Y-%m-%dT%H:%M:%SZ)
built on        : $(uname -sr)
kernel          : 5.10.43 + KernelSU 3.3.1 (CONFIG_KSU=m, kernelsu.ko in /vendor/etc/kernelsu)
graphics        : virtio-gpu + minigbm (crosvm compatible)
EOF
cd "$H" && sha256sum * > SHA256SUMS

echo "[2/3] pack houdini"
tar -cf - kernel-ranchu ramdisk.img system.img vendor.img product.img \
         system_ext.img userdata.img vbmeta.img vendor_boot.img \
         BUILD-INFO.txt SHA256SUMS | xz -T0 -1 > "$REL/EasyDroid-aosp12-houdini.tar.xz"
ls -la "$REL/EasyDroid-aosp12-houdini.tar.xz" | awk '{print $5, $9}'

echo "[3/3] refresh SHA256SUMS"
cd "$REL" && sha256sum *.tar.xz > SHA256SUMS
cat SHA256SUMS
echo "PACK_DONE"