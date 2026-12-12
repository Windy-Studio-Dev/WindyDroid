# 已知问题

当前版本（v0.1.0-alpha）的状态与限制。

## 图形

- **crosvm 下 Vulkan 为软件实现**：默认使用 `vulkan.pastel`（SwiftShader）。
  硬件 Vulkan（gfxstream → 宿主 GPU）正在通过自编 `gfxstream_backend.dll` 推进，
  目前 host 侧已启用 Vulkan（`Vulkan enabled? 1`），但 guest 侧
  `VulkanStreamGuest` 仍需 `/dev/goldfish_address_space` 设备节点。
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
