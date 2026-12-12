#!/bin/bash
# Build the libhoudini variant. Same tree, different ARM translator:
# EASYDROID_NATIVE_BRIDGE=houdini selects nativebridge/copy_files_houdini.mk.
# The graphics (minigbm) and KernelSU work is translator-independent, so this
# build inherits both from the same device tree.
source /home/buildaosp/.easydroid-env.sh
cd /home/buildaosp/easydroid-aosp
source build/envsetup.sh
lunch easydroid_x86_64-userdebug
export EASYDROID_NATIVE_BRIDGE=houdini
export USE_CCACHE=0
export CCACHE_DISABLE=1
make -j16 2>&1 | tail -400
echo "HOUDINI_BUILD_DONE"