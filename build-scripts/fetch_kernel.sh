#!/bin/bash
# Fetch the exact kernel/common commit the goldfish prebuilt was built from.
# Source of truth: kernel/prebuilts/5.10/x86_64/manifest.xml in the AOSP tree,
# which records  common @ 5b153f189546d4dc818931f58fd5b5d16f445d41
# (upstream android12-5.10-m2107, tag android12-5.10-2021-07_r5).
# The prebuilt's own version string confirms it:
#   Linux version 5.10.43-android12-9-00031-g5b153f189546-ab7618735
set -e
export https_proxy=http://127.0.0.1:7890 http_proxy=http://127.0.0.1:7890

KROOT=/home/buildaosp/kernel-src
COMMIT=5b153f189546d4dc818931f58fd5b5d16f445d41

mkdir -p "$KROOT"
cd "$KROOT"
if [ ! -d common/.git ]; then
    echo "[kernel] cloning kernel/common (this takes a while)"
    git clone --filter=blob:none --no-checkout \
        https://android.googlesource.com/kernel/common common
fi
cd common
echo "[kernel] fetching commit $COMMIT"
git fetch origin "$COMMIT" --depth 1 2>/dev/null || git fetch origin --tags
git checkout "$COMMIT"
echo "[kernel] checked out:"
git log --oneline -1
make kernelversion 2>/dev/null || true
echo "KERNEL_FETCH_DONE"