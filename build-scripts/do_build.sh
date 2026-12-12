#!/bin/bash
source /home/buildaosp/.easydroid-env.sh
cd /home/buildaosp/easydroid-aosp
source build/envsetup.sh
lunch easydroid_x86_64-userdebug
# ccache disabled: it errors "Read-only file system" because AOSP invokes it with
# PWD=/proc/self/cwd, which the sandbox exposes read-only. The out/ tree already
# holds 80G of previous build output, so an incremental build is fast without it.
export USE_CCACHE=0
export CCACHE_DISABLE=1
make -j20 2>&1 | tail -400
echo "BUILD_DONE"