# Patches / 构建资产

本目录保存服务器（`root@100.89.4.92`）上的 AOSP guest 侧改动与构建脚本，
用于迁移到新服务器时一键重放，避免传输整个 AOSP 树（150GB+）。

## goldfish-opengl.patch

对 `device/generic/goldfish-opengl/` 的全部改动（相对 repo 同步基线），共 9 个文件：

| 文件 | 改动要点 |
|---|---|
| `shared/GoldfishAddressSpace/include/goldfish_address_space.h` | ASG hostmem ops / map_hostmem 声明 |
| `shared/GoldfishAddressSpace/include/goldfish_address_space_android.impl` | CONTEXT_CREATE 发 `create.res_handle`；resp buffer 放大到 12288+1MiB |
| `shared/GoldfishAddressSpace/include/virtio_gpu_next.h` | RESOURCE_MAP_BLOB ioctl 定义 |
| `system/OpenglSystemCommon/AddressSpaceStream.cpp` | 跳过 blob hostmem，直接用 resp buffer 作为 ring+buffer |
| `system/OpenglSystemCommon/VirtioGpuPipeStream.cpp/.h` | virtio-gpu pipe 流 |
| `system/hwc2/Device.cpp` / `GuestComposer.cpp` | HWC2 GuestComposer 修复（cuttlefish 配置守卫等） |
| `system/vulkan_enc/ResourceTracker.cpp` | Vulkan hostmem 追踪修复 |

在新服务器上重放：

```bash
cd $AOSP/device/generic/goldfish-opengl
git apply /path/to/goldfish-opengl.patch
```

## build-scripts/

构建脚本（`/home/buildaosp/*.sh`），用于 libndk / houdini 两套镜像的
构建、KernelSU 导出、打包、上传。

## 内核配置要点（kernel-out/.config 增量）

```
CONFIG_DRM_VIRTIO_GPU=m        # 用内核树源码重编 virtio-gpu（替代预编译 6a14bda94ee6）
CONFIG_VIRTIO_DMA_SHARED_BUFFER=m
CONFIG_KSU=m                   # KernelSU 模块化
CONFIG_KSU_X86_PATCH_SYSCALL_DISPATCHER=y
```

virtio-gpu.ko 编译命令（在内核树）：

```bash
cd /home/buildaosp/kernel-src/common
export ARCH=x86_64 LLVM=1 LLVM_IAS=1
export CC=$AOSP/prebuilts/clang/host/linux-x86/clang-r416183b1/bin/clang
export PATH=$AOSP/prebuilts/clang/host/linux-x86/clang-r416183b1/bin:$PATH
make O=/home/buildaosp/kernel-out -j8 drivers/gpu/drm/virtio/virtio_gpu.ko
make O=/home/buildaosp/kernel-out -j8 drivers/virtio/virtio_dma_buf.ko
```

## 转译层（专有，GitHub 上没有）

```
/home/buildaosp/EasyDroid/nb_research/ndk11.zip      14 MB
/home/buildaosp/EasyDroid/nb_research/houdini11.zip  98 MB
```

这两个文件必须随迁（rsync / release asset），不可从源码重建。
