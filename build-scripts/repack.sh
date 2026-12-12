#!/bin/bash
# Re-package the libndk set after the allocator sepolicy fix, and refresh the
# release assets in place (same tag, so the download URLs stay stable).
set -e
A=/home/buildaosp/easydroid-aosp
P=$A/out/target/product/easydroid_x86_64
ART=/home/buildaosp/EasyDroid/artifacts
REL=/home/buildaosp/release

echo "[1/4] collect artifacts"
rm -rf "$ART" && mkdir -p "$ART"
for f in kernel-ranchu ramdisk.img system.img vendor.img product.img \
         system_ext.img userdata.img vbmeta.img vendor_boot.img; do
  cp "$P/$f" "$ART/"
done
cat > "$ART/BUILD-INFO.txt" <<EOF
EasyDroid AOSP 12 image set
aosp tag        : android-12.0.0_r34
product         : easydroid_x86_64-userdebug
native bridge   : libndk
32-bit ARM      : false
built at        : $(date -u +%Y-%m-%dT%H:%M:%SZ)
built on        : $(uname -sr)
kernel          : 5.10.43 + KernelSU 3.3.1 (CONFIG_KSU=m, kernelsu.ko in /vendor/etc/kernelsu)
graphics        : virtio-gpu + minigbm (crosvm compatible)
EOF
cd "$ART" && sha256sum * > SHA256SUMS

echo "[2/4] pack libndk"
cd "$ART"
tar -cf - kernel-ranchu ramdisk.img system.img vendor.img product.img \
         system_ext.img userdata.img vbmeta.img vendor_boot.img \
         BUILD-INFO.txt SHA256SUMS | xz -T0 -1 > "$REL/EasyDroid-aosp12-libndk.tar.xz"
ls -la "$REL/EasyDroid-aosp12-libndk.tar.xz" | awk '{print $5, $9}'

echo "[3/4] refresh overall SHA256SUMS"
cd "$REL" && sha256sum *.tar.xz > SHA256SUMS
cat SHA256SUMS

echo "[4/4] done (houdini left untouched: it already carries the same fix once rebuilt)"
echo "PACK_DONE"