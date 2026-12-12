# 图形栈

WindyDroid 在 crosvm 下使用一套「非 goldfish-pipe」的图形栈，目标是硬件加速。

## 分层

```
应用
 └─ OpenGL ES / Vulkan
     ├─ OpenGL ES：libEGL_angle + libGLESv2_angle（ANGLE）
     └─ Vulkan：vulkan.pastel（SwiftShader）或 vulkan.ranchu（gfxstream）
         └─ gralloc.minigbm（缓冲区分配，仅依赖 /dev/dri/renderD128）
             └─ hwcomposer.ranchu（GuestComposer：GPU 合成 + DrmPresenter 输出）
                 └─ virtio-gpu（crosvm）
                     └─ 宿主 GPU（ANGLE → D3D11）
```

## 关键属性

| 属性 | 值 | 作用 |
| --- | --- | --- |
| `ro.hardware.egl` | `angle` | 选择 ANGLE 作为 EGL 实现 |
| `ro.hardware.vulkan` | `pastel` / `ranchu` | Vulkan HAL |
| `ro.hardware.gralloc` | `minigbm` | 缓冲区分配器 |
| `ro.hardware.hwcomposer` | `ranchu` | HWC2 实现 |
| `ro.sf.lcd_density` | `320` | 屏幕密度（crosvm 无 qemu-props 注入，必须内置） |
| `ro.opengles.version` | `196610` | GLES 3.1 |

## 多分辨率

`hwservicemanager.external.displays` 每 5 个数一组 `(id,width,height,dpi,flag)`，
每组创建一个 display：

```
hwservicemanager.external.displays=1,1920,1080,320,0,2,1280,720,320,0
```

## 为什么不用 libEGL_emulation

`libEGL_emulation` 是 QEMU/goldfish 专用通道，依赖 `pipe:opengles` 协议。
crosvm 没有实现该 pipe 服务，因此在该栈下 EGL 会报 `no suitable EGLConfig found`。
ANGLE + Vulkan 是 crosvm 官方（cuttlefish）路径，不依赖 pipe。

## 自编 gfxstream

crosvm 的 gfxstream 后端依赖 `libgfxstream_backend.dll`。AOSP 自带的是较新版本，
其 C API（`gfxstream_backend_*` / `pipe_virgl_renderer_*`）与 crosvm 0.1.90 使用的
rutabaga 期望的旧 API（`stream_renderer_*`）存在差异，本项目通过一层兼容层适配，
并修正了新旧 API 之间 `renderer_flags` bit5 的极性差异（旧：USE_VK，新：NO_VK）。

## Vulkan 传输：必须是 `virtio-gpu-asg`

guest 的 Vulkan 编码器 `libvulkan_enc` 并不走普通 `virtio-gpu`，它依赖
**Goldfish Address Space（ASG）** 共享内存传输：

```
/dev/goldfish_address_space
/dev/goldfish_sync
```

因此内核命令行必须是：

```
androidboot.qemu.gltransport.name=virtio-gpu-asg
```

用 `virtio-gpu` 或 `virtio-gpu-pipe` 时，`libvulkan_enc` 会静默失败，
表现为 `vkEnumeratePhysicalDevices` 返回 0，ANGLE 报
`VK_ERROR_INITIALIZATION_FAILED`（外层看起来是 `no suitable EGLConfig found`）。

改用 ASG 后可以观察到：

```
D goldfish-address-space: virtgpu_address_space_create_context_with_subdevice:
    resp bo: 1 resid 3 mapped 0x7cbbe7935000
```

即 context 创建与 BO 映射成功。

## host 侧必须开启的 renderer flags

crosvm 的 `GpuParameters` 在 Windows 上不会把 `external_blob` / `system_blob`
传给 gfxstream，需要在 `devices/src/virtio/gpu/mod.rs` 里强制：

```rust
.set_use_external_blob(true)
.set_use_system_blob(true)
```

对应 gfxstream 的 `STREAM_RENDERER_FLAGS_USE_EXTERNAL_BLOB`(bit6) 与
`USE_SYSTEM_BLOB`(bit7)。

## host 侧必须开启的 feature：VulkanAllocateHostMemory

guest 的 Vulkan HAL 用 hostmem 分配环形缓冲与命令缓冲。host 若未开启该 feature：

```
E goldfish-address-space: virtgpu_address_space_allocate_hostmem:
    Failed to resource create v2: No space left on device (errno 28)
```

随后 `GFXSTREAM_CONTEXT_CREATE` 会因资源未注册而失败：

```
E [virtio_gpu_frontend.cpp(214)] ASG coherent resource 10 not found
```

该 feature 在 `google/gfxstream` 的 `host/features/include/gfxstream/host/features.h`
里定义，`BoolFeatureInfo` 构造默认 `false`，需要改成默认 `true`（或加带初始值的重载）。

## 关于 gfxstream 版本

AOSP 树里的 `device/generic/vulkan-cereal` 是**新 API**（`gfxstream_backend_init` /
`pipe_virgl_renderer_*`），与 crosvm 0.1.90 使用的旧 API（`stream_renderer_*`）不兼容，
且不含 `VulkanAllocateHostMemory`。

**`google/gfxstream` 上游仓库**同时具备两者，是唯一可行的源码：

- 旧 API：`host/virtio_gpu_gfxstream_renderer.cpp` 导出 33 个 `stream_renderer_*`
- 新 feature：`host/features/.../features.h`

构建方式（Windows）：

```powershell
cmake -S <gfxstream> -B <gfxstream>/build -G Ninja `
      -DCMAKE_C_COMPILER=clang-cl.exe -DCMAKE_CXX_COMPILER=clang-cl.exe `
      -DBUILD_STANDALONE=ON `
      "-DCMAKE_CXX_FLAGS=-D_ALLOW_COMPILER_AND_STL_VERSION_MISMATCH"
cmake --build <gfxstream>/build -j 8
```

注意两点：用 **clang-cl** 而不是 cl（GNU 扩展）；MSVC STL 要求 Clang 19+，
用 `_ALLOW_COMPILER_AND_STL_VERSION_MISMATCH` 绕过。

## ASG ping 与 hostmem 的完整链路

guest 的 `AddressSpaceStream` 创建流程（`createVirtioGpuAddressSpaceStream`）：

1. `virtgpu_address_space_create_context_with_subdevice` — 建 ASG context
2. `ping_with_response(ASG_GET_RING)` — 期望 `size` 返回 ring 大小
3. `ping_with_response(ASG_GET_BUFFER)` — 期望 `size` 返回 buffer 大小
4. `ping_with_response(ASG_SET_VERSION)` — 期望 `metadata` 返回 hostmem id
5. `allocate_hostmem(ringSize + bufferSize, hostmemId)`

host 侧对应实现分布在：

- `host/virtio_gpu_frontend.cpp` — 命令分发（`processAddressSpaceCommand`）
- `host/virtio_gpu_context.cpp` — `PingAddressSpaceGraphicsInstance`
- `host/address_space/address_space_graphics.cpp` — `perform()`，真正处理
  `ASG_GET_RING` / `ASG_GET_BUFFER` / `ASG_SET_VERSION` / `ASG_GET_CONFIG`

**上游版本的缺口**：`processAddressSpaceCommand` 没有处理
`GFXSTREAM_CONTEXT_PING_WITH_RESPONSE`（0x1003），落到 `default` 直接返回成功，
guest 读到的 `size` 全是 0，于是 `hostmem size: 0` → `resource create v2` 返回
ENOSPC。

本仓库的实现补上了这个分支：把 `gfxstreamContextPing` 头之后的负载当作
`AddressSpaceDevicePingInfo` 转发给 ASG 设备，再把结果回写。因为 guest 的
`address_space_ping` 比 host 的 `AddressSpaceDevicePingInfo` 小，回写时只拷贝
实际存在的字节数（`metadata` / `size` 是两者共有的前两个 64 位字段）。

**仍未解决**：guest 用 `resourceId=2` 做 ping，但 ASG 实例是随
`GFXSTREAM_CONTEXT_CREATE(resourceId=10)` 注册的，而资源 10 在 host 侧从未创建
（`ASG coherent resource 10 not found`）。这需要 guest 内核
`goldfish_address_space.ko` 的资源 ID 约定，或对应版本的驱动源码才能对齐。

## 剩余阻塞的精确来源

guest 内核模块 `goldfish_address_space.ko`（预编译，`scmversion=g6a14bda94ee6`，
`vermagic=5.10.43-android12-9-00007-g5b153f189546`）中的 virtio-ASG 实现，
比 `kernel/common-modules/virtual-device` 的公开分支（`android12-5.10` /
`android13-5.10`）都要新——后者的 `goldfish_address_space.c` 只有 QEMU 的 PCI 版本，
没有 `virtgpu_address_space_*`。

因此它的资源 ID 约定无法从公开源码确认：

- `GFXSTREAM_CONTEXT_CREATE` 携带 `resourceId=10`
- `GFXSTREAM_CONTEXT_PING_WITH_RESPONSE` 携带 `resourceId=2`

而 host 侧 `mResources` 只有 2、3（由 `RESOURCE_CREATE_3D` 创建），资源 10 从未出现，
导致 ASG 实例注册失败、后续 ping 全部 `ASG not found`。

要打通这一环，需要与 `6a14bda94ee6` 对应的内核模块源码（含 virtio-ASG 实现），
或换用与该模块版本匹配的 guest 镜像。

## hostmem 的真实实现路径

`virtgpu_address_space_allocate_hostmem` 不在内核模块里，而在用户态静态库
`libGoldfishAddressSpace`（`shared/GoldfishAddressSpace/include/goldfish_address_space_android.impl`）：

```c
drm_rc_blob.blob_mem   = VIRTGPU_BLOB_MEM_HOST;   // == VIRTGPU_BLOB_MEM_HOST3D == 2
drm_rc_blob.blob_flags = VIRTGPU_BLOB_FLAG_MAPPABLE;
drm_rc_blob.blob_id    = hostmem_id;
drm_rc_blob.size       = size;
drmIoctl(fd, DRM_IOCTL_VIRTGPU_RESOURCE_CREATE_BLOB, &drm_rc_blob);
```

失败即 `abort()`，这就是分配器服务 SIGABRT 的来源。

已确认的前提条件都满足：

- guest 内核：`[drm] features: +virgl +edid +resource_blob +host_visible`、
  `Host memory window: 0x400000000 +0x200000000`
- crosvm：`features()` 无条件声明 `VIRTIO_GPU_F_RESOURCE_BLOB`，
  `GpuCommand::decode` 也处理 `VIRTIO_GPU_CMD_RESOURCE_CREATE_BLOB`
- 但全量扫描 1600 万行 host 日志，**没有任何 `ResourceCreateBlob` 命令到达**

即 ioctl 在 guest 内核内部就返回了 ENOSPC，从未发出 virtio 命令。
而当前构建用的 `kernel/common @ 5b153f18` 里，`virtgpu_drm.h` **没有 BLOB 相关定义**、
`virtgpu_object.c` 也没有 blob 创建代码——与运行日志中的 `+resource_blob` 矛盾。

结论：镜像里运行的 virtio-gpu 驱动与 `kernel-src/common` 的源码不一致，
需要先把这个差异查清，才能定位 ENOSPC 的确切分支。

## 硬件 Vulkan 攻坚进展（最新）

自编 `google/gfxstream` 上游源码（clang-cl，240/240 零失败）后，逐一修复了
新旧协议的全部差异：

1. **CONTEXT_CREATE 字段语义**：guest 发的是 `subdevice_type`（=10），host 期望
   `resourceId`。修复：guest 改发 `create.res_handle`（resp buffer 资源 ID）。
2. **resp buffer 大小**：新协议要求 CONTEXT_CREATE 的资源 ≥ ring+buffer
   （12288 + 1 MiB），旧 guest 只建 4096 字节。修复：guest 放大到 1060864 字节。
3. **VirtioGpuResource::Map**：只支持 blob 内存，不支持 ATTACH_BACKING 的
   PIPE_BUFFER。修复：backing iovec 时直接返回 iov 的 HVA。
4. **VulkanAllocateHostMemory**：默认关闭导致 hostmem 分配 ENOSPC。
   修复：`features.h` 里 `BoolFeatureInfo` 增加带初始值的重载，该特性默认 true。
5. **PING_WITH_RESPONSE（0x1003）**：上游完全没实现，落到 default 返回成功但
   不写响应。修复：实现该 opcode，并把响应写回 guest mmap 的 resp buffer
   （`VirtioGpuContext` 保存每个 ASG 资源的 resp HVA）。

**已验证工作**：
- host 选中真实 GPU：`NVIDIA GeForce GTX 1060 3GB, Vulkan 1.4.312`
- `VkEmulation` 初始化：`externalMemoryMode: OpaqueWin32`
- ASG context 创建：`resp bo: 1 resid 2 mapped ...`，CONTEXT_CREATE 与 PING 的
  resourceId 一致
- crosvm 侧 fence 完整链路：`fence_encode` 写回 flags=0x1 + fence_id，
  `fence_decide` 显示 completed == fence_id 立即放回 descriptor

**最后一个阻塞**：guest 的 `DRM_IOCTL_VIRTGPU_WAIT`（等 resp buffer 的 fence）
始终 EBUSY。crosvm 侧 fence 已正确写回，但 guest 内核没有 signal fence。
根因指向**预编译的 `virtio-gpu.ko`（`scmversion=g6a14bda94ee6`）**与内核树
（`5b153f18`）的 fence 处理差异。

下一步：用 `kernel/common @ 5b153f18` 源码重编 `virtio-gpu.ko`（该树的
`virtgpu_vq.c` 有完整的 `dequeue_ctrl_func → fence_event_process` 链路），
替换预编译模块。注意该树无 blob 支持，但 ASG 已改用 PIPE_BUFFER +
ATTACH_BACKING，不再依赖 blob。

## 硬件 Vulkan：fence 死锁已修复（重大突破）

用内核树（`5b153f18`）源码重编的 `virtio-gpu.ko` + `virtio_dma_buf.ko` 替换预编译
（`6a14bda94ee6`）后，**ASG fence 死锁彻底解决**：

```
allocator@3.0-service: ping returned. context ring and buffer sizes 12288 1048576
surfaceflinger:        ping returned. context ring and buffer sizes 12288 1048576
EBUSY 计数: 0
```

旧预编译驱动 fence 不 signal 的假设得到证实。配套修复（本轮全部验证生效）：

1. **virtio-gpu.ko 重编**（内核树源码）→ fence signal 正常，ASG ping 返回真实大小
2. **zram 禁用**（`init.ranchu.rc` swapon_all 注释 + `fstab.ranchu` zram 行注释）
   → 修复 `do_swap_page` 内核 panic（低内存 + zram 在 crosvm 下崩溃）
3. **sensors hals.conf 清空** → 修复 sensors multihal SIGABRT（依赖 /dev/goldfish_pipe）
4. **ro.sf.lcd_density=320 + ro.opengles.version=196610** 补进设备树 → SurfaceFlinger
   不再报 "lcd_density must be defined"

## 剩余问题（下一轮）

第三个 ASG 流（EGL render thread，context 6）创建失败：

```
[drm:virtio_gpu_dequeue_ctrl_func] *ERROR* response 0x1200 (command 0x207)
[gfxstream] failed to ping ASG instance on context 6 resource 0: ASG not found
```

- `0x207` = RESOURCE_CREATE_3D，crosvm 返回 ERR_UNSPEC(0x1200)
- 前两个 ASG 资源（allocator id=2、surfaceflinger id=3，1060864 PIPE_BUFFER）成功
- 第三个同规格资源创建失败 → resp_resid=0 → ping 失败 → RenderEngine 卡在
  "Threaded RenderEngine with SkiaGL Backend" → Watchdog 杀 system_server
- 方向：gfxstream `VirtioGpuResource::Create` 对第三个资源失败的原因
  （疑似资源 ID 分配/冲突），或 guest 内核 virtio-gpu 资源 ID 复用

