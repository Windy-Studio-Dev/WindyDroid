# 已知问题

当前版本（v0.1.0-alpha）的状态与限制。

## 图形

- **crosvm 下 Vulkan 目前使用软件实现**（`vulkan.pastel` / SwiftShader）。
- **硬件 Vulkan 的阻塞点已经定位**（详见 [graphics-stack.md](graphics-stack.md)）：
  1. 传输必须是 `virtio-gpu-asg`（已确认可用，context 与 BO 均能建立）
  2. host 需开启 `ExternalBlob` / `SystemBlob`（crosvm 侧已强制开启）
  3. host 需开启 `VulkanAllocateHostMemory`（需自编 `google/gfxstream` 上游版本）
  4. 当前剩余问题：分配器服务首次 `resource create v2` 仍返回 ENOSPC，
     导致 SurfaceFlinger 的 `eglInitialize` 静默阻塞
- **QEMU 下**：使用 goldfish 图形栈，硬件加速正常。

## 系统

- **Lawnchair 的 recents（TouchInteractionService）偶发绑定失败**，
  不影响桌面与普通应用使用。
- **KernelSU 默认不加载**，需要手动 `insmod /vendor/etc/kernelsu/kernelsu.ko`。
- **GApps 需在构建期注入**：`/system` 只读且 `ro.control_privapp_permissions=enforce`，
  运行期无法安装 Play 商店。

## 兼容性

- 仅支持 x86_64 宿主（Windows 10/11 + WHPX）。
- ARM 应用依赖转译层：AMD 主机用 libndk，Intel 主机用 houdini。
