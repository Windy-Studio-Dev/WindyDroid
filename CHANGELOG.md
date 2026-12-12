# 更新日志

## v0.1.0-alpha

首个公开的 alpha 预览版。

### 新增

- AOSP 12（`android-12.0.0_r34`）x86_64 设备树
- ARM 转译层双版本：`libndk`（AMD）与 `houdini`（Intel）
- Lawnchair 桌面 + 品牌资源（开机动画、壁纸）
- KernelSU 以**内核模块**形式内置（`kernelsu.ko`，可 `insmod` / `rmmod`）
- Google 服务安装器（`--gapps-url` + `--gapps-sha256`）
- crosvm 图形栈：ANGLE + Vulkan + minigbm + `GuestComposer`
- 多分辨率支持（`hwservicemanager.external.displays`）
- 自编 gfxstream 后端（`gfxstream_backend.dll`，host 侧 Vulkan 已启用）

### 已知问题

见 [docs/known-issues.md](docs/known-issues.md)。
