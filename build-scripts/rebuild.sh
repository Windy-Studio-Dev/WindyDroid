#!/bin/bash
source /home/buildaosp/.easydroid-env.sh
cd /home/buildaosp/easydroid-aosp
source build/envsetup.sh
lunch easydroid_x86_64-userdebug
export USE_CCACHE=0 CCACHE_DISABLE=1
make -j16 2>&1 | tail -60
echo "BUILD_DONE"