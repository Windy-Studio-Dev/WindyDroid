#!/bin/bash
# Build the goldfish 5.10.43 kernel (commit 5b153f18) with KernelSU as a module.
#
# CONFIG_KSU=m -> kernelsu.ko, loadable at runtime, so root is opt-in.
# CONFIG_KSU_X86_PATCH_SYSCALL_DISPATCHER=y is required by KernelSU >= 3.3 on
# x86_64: core/init.c hard-errors without it (or without X86_FEATURE_INDIRECT_SAFE,
# which this kernel does not have).
#
# -j8 instead of -j20: linking vmlinux peaks above 11 GB RSS (ld.lld was OOM-killed
# at -j20 on a 23 GB box). The kernel build is not the bottleneck here; a single
# successful run matters more than a fast one.
set -e
A=/home/buildaosp/easydroid-aosp
K=/home/buildaosp/kernel-src/common
CLANG=$A/prebuilts/clang/host/linux-x86/clang-r416183b1/bin/clang
OUT=/home/buildaosp/kernel-out
JOBS=${JOBS:-8}

cd $K
export ARCH=x86_64
export LLVM=1
export LLVM_IAS=1
export CC=$CLANG
export PATH=$A/prebuilts/clang/host/linux-x86/clang-r416183b1/bin:$PATH

echo "[kernel] configuring"
make O=$OUT gki_defconfig
scripts/config --file $OUT/.config \
    -e MODULES -e KPROBES -e KALLSYMS_ALL \
    -m KSU -e KSU_X86_PATCH_SYSCALL_DISPATCHER
make O=$OUT olddefconfig

echo "[kernel] KSU settings:"
grep -E "^CONFIG_KSU|^CONFIG_MODULES=|^CONFIG_KPROBES=|^CONFIG_KALLSYMS_ALL=" $OUT/.config

echo "[kernel] building bzImage with -j$JOBS"
make O=$OUT -j$JOBS bzImage

echo "[kernel] building modules with -j$JOBS"
make O=$OUT -j$JOBS modules

echo "[kernel] results:"
ls -la $OUT/arch/x86/boot/bzImage
find $OUT -name "kernelsu.ko" -exec ls -la {} \;
echo "KERNEL_BUILD_DONE"