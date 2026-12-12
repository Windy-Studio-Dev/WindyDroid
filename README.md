<p align="center">
  <img src="logo.png" alt="WindyDroid logo" width="320">
</p>

# WindyDroid

[![License: Apache-2.0](https://img.shields.io/badge/license-Apache--2.0-blue.svg)](LICENSE)
[![AOSP 12](https://img.shields.io/badge/AOSP-12%20(android--12.0.0_r34)-orange.svg)](#)
[![Platform: x86_64](https://img.shields.io/badge/platform-x86__64-4B5563.svg)](#)

实验性的 AOSP 定制 Android 操作系统。为 [EasyDroid](https://github.com/Windy-Xiaofei/EasyDroid)（Windows 桌面 Android 模拟器）提供系统镜像，后续计划适配真机。

**一句话：EasyDroid 负责「跑」，WindyDroid 负责「系统」。**

本仓库存的是 AOSP 的**定制源码与配置**——设备树、源码补丁、构建清单、品牌资源；
构建产物（镜像）通过 **GitHub Releases** 发布，见下方「获取镜像」。

---

## 特性

- **AOSP 12（android-12.0.0_r34）** 基础，goldfish x86_64 仿真设备树
- **ARM 转译层**：libndk（Google）与 houdini（Intel）双版本，按主机 CPU 自动选择
  - AMD 主机 → libndk；Intel 主机 → houdini
- **Lawnchair 桌面**：替换默认 Launcher，接管 recents / Home
- **品牌定制**：自绘开机动画、默认壁纸、产品化 build.prop
- **源头裁剪**：`local_manifests/easydroid-trim.xml` 剪掉内核预编译与上游 CI 工具，省 2-4GB

### crosvm 原生图形栈（ANGLE + Vulkan）

早期配置在 crosvm 下会崩在 `no suitable EGLConfig found`：AOSP 的 `libEGL_emulation`
是 QEMU/goldfish 专用通道，crosvm 没有实现那套 pipe 协议。本仓库改用 **crosvm 官方
的 cuttlefish 图形栈**：

- `ro.hardware.egl=angle` + `libEGL_angle` / `libGLESv2_angle`：OpenGL ES 1.1 / 2.0 / 3.1
- `ro.hardware.vulkan=pastel` + `vulkan.pastel`：Vulkan 1.2，提供 `VK_KHR_android_surface`
- `hwcomposer.ranchu`：`GuestComposer` 做 **GPU 合成**，`DrmPresenter` 输出到 virtio-gpu DRM
- `gralloc.minigbm` / `mapper@4.0-impl.minigbm`：只依赖 `/dev/dri/renderD128`
- 传输走 **virtio-gpu 原生 context**（`androidboot.qemu.gltransport.name=virtio-gpu`），
  不再依赖 goldfish pipe

> **当前状态**：这套图形栈已让系统在 crosvm 下走到 `BOOT_COMPLETED`
> （SurfaceFlinger、SystemUI、Launcher 全部正常起来，无 Watchdog 重启）。
> OpenGL ES 由 ANGLE 提供；Vulkan 目前经由 `vulkan.pastel`（SwiftShader）。
> 硬件 Vulkan（gfxstream → 宿主 GPU，经过自编的 `gfxstream_backend.dll`）正在推进中。

**多分辨率**：`hwservicemanager.external.displays`，每 5 个数一组
`(id,width,height,dpi,flag)`，每组一个 display：

```
hwservicemanager.external.displays=1,1920,1080,320,0,2,1280,720,320,0
```

### KernelSU（可选 root）

内核从源码编译（`kernel/common` @ `5b153f18`，5.10.43），KernelSU 以**模块**方式内置，
默认不加载：

```bash
insmod /vendor/etc/kernelsu/kernelsu.ko   # 启用 root
rmmod kernelsu                            # 关闭
```

`:m` 模式需要导出 54 个内核内部符号（SELinux 内部符号为主），并开启
`CONFIG_KSU_X86_PATCH_SYSCALL_DISPATCHER`。

### Google 服务安装器

`easydroid-image-patcher --gapps-url <url> --gapps-sha256 <hash>` 把 GApps 注入
system 分区。Play 商店与 GMS 必须在 `/system/priv-app` 且权限白名单齐备，
运行期无法安装（镜像设了 `ro.control_privapp_permissions=enforce`，`/system` 只读）。

---

## 文档

| 文档 | 内容 |
| --- | --- |
| [架构](docs/architecture.md) | 镜像组成、启动链路、与 EasyDroid 的关系 |
| [图形栈](docs/graphics-stack.md) | ANGLE / Vulkan / minigbm / GuestComposer，多分辨率，自编 gfxstream |
| [从零构建](docs/build-aosp12.md) | AOSP 12 完整构建教程 |
| [已知问题](docs/known-issues.md) | 当前版本的限制与状态 |
| [更新日志](CHANGELOG.md) | 版本变更记录 |
| [参与贡献](CONTRIBUTING.md) | 提交规范与 PR 流程 |

---

## 项目结构

```
device/
  easydroid/easydroid_x86_64/   AOSP 设备树（直接铺进 AOSP checkout 的 device/easydroid/）
    AndroidProducts.mk          注册产品：lunch easydroid_x86_64-userdebug
    easydroid_x86_64.mk         产品定义：继承 goldfish、移除 Launcher3、接入 Lawnchair
    BoardConfig.mk              板级配置：goldfish 基座、转译层 ABI、AVB 关闭、sepolicy
    config.fs                   复制 blob 的文件模式
    lawnchair/                  Lawnchair 模块（Android.bp + 特权权限）
    nativebridge/               转译层接入点（copy 列表由脚本生成）
local_manifests/
  easydroid-trim.xml            repo 本地清单（裁剪）
patches/
  easydroid-launcher.json       源码补丁（Lawnchair 设为 recents/Home，幂等）
pictures/
  壁纸.png / 标志.png            品牌源图（prepare 生成开机动画/壁纸）
docs/
  build-aosp12.md               从零构建完整教程
```

> 构建时自动生成的产物不入库：`branding/`（开机动画/壁纸）、`prebuilts/`（转译层二进制）、
> `copy_files_*.mk`、`sepolicy/`、`Lawnchair.apk`。它们由构建脚本从 `pictures/` 与
> 转译层 zip 生成。

---

## 获取镜像

现成镜像发布在 GitHub Releases，每个 Release 附 `SHA256SUMS`：

> **AMD 用户下载 `libndk` 版；Intel 用户下载 `houdini` 版。**
> 两个版本除转译层外完全相同（都带 KernelSU、GApps 安装器、crosvm 图形栈）。

| 资产 | 转译层 | 适用主机 |
| --- | --- | --- |
| `EasyDroid-aosp12-libndk.tar.xz` | libndk（Google） | **AMD CPU** |
| `EasyDroid-aosp12-houdini.tar.xz` | houdini（Intel） | **Intel CPU** |

下载后解压到 EasyDroid 的图像目录，EasyDroid 自动识别
`kernel-ranchu` / `system.img` / `vendor.img` / `product.img` / `userdata.img`。
校验命令：

```powershell
cd <解压目录>
sha256sum -c SHA256SUMS   # 或 Get-FileHash 逐个比对
```

---

## 与 EasyDroid 的关系

```
                构建 (远端 Linux)                    运行 (Windows)
WindyDroid ───────────────► 镜像 (GitHub Release) ────► EasyDroid
设备树/补丁/品牌                 tar.xz + SHA256SUMS           QEMU/crosvm 启动
```

- **WindyDroid**：系统的「源头」，产出镜像
- **EasyDroid**：系统的「消费者」，只下载并运行镜像

---

## 路线图

- [x] AOSP 12 设备树 + 品牌定制
- [x] ARM 转译层（libndk / houdini）
- [x] 镜像 GitHub Release 发布
- [x] crosvm 后端直载启动（`BOOT_COMPLETED` 已验证）
- [ ] crosvm 硬件 Vulkan（自编 gfxstream 后端）
- [ ] 真机适配（骁龙平台）

---

## 许可

[Apache License 2.0](LICENSE)。
上游 AOSP 及其组件遵循各自许可证（Apache-2.0 / GPL-2.0 / BSD 等）；本仓库的定制内容以 Apache-2.0 发布。