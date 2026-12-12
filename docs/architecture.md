# 架构

WindyDroid 是「系统侧」，EasyDroid 是「宿主侧」。两者通过 GitHub Releases 交换镜像。

```
┌──────────────────────────────────────────────────────────┐
│ EasyDroid (Windows, Rust + Tauri)                        │
│   窗口 / 按键映射 / 插件 / 安装器                          │
└───────────────┬──────────────────────────────────────────┘
                │ 启动
┌───────────────▼──────────────────────────────────────────┐
│ 虚拟化后端：QEMU+WHPX 或 crosvm+WHPX                       │
└───────────────┬──────────────────────────────────────────┘
                │ virtio / goldfish 设备
┌───────────────▼──────────────────────────────────────────┐
│ WindyDroid 镜像（AOSP 12, x86_64）                         │
│  init → zygote → SystemServer → SurfaceFlinger → Launcher │
└──────────────────────────────────────────────────────────┘
```

## 镜像组成

| 分区 | 内容 |
| --- | --- |
| `system.img` | AOSP 12 平台 + ARM 转译层（libndk 或 houdini） |
| `vendor.img` | 设备 HAL：gralloc、HWC、EGL/Vulkan、sensors、audio 等 |
| `product.img` | Lawnchair 桌面、品牌资源 |
| `kernel-ranchu` | 自编 5.10.43 内核（含 KernelSU `kernelsu.ko`） |
| `ramdisk.img` | 第一/二阶段 init |

## 启动链路

1. `bootloader`（crosvm/QEMU）加载 `kernel-ranchu` + `ramdisk.img`
2. 第一阶段 init 挂载分区，切换到 `system` 分区继续
3. `zygote` → `SystemServer` 启动全部系统服务
4. `SurfaceFlinger` 通过 HWC2 拿到显示，`ActivityManager` 在
   `finishBooting()` 里置 `sys.boot_completed=1`

`BOOT_COMPLETED` 广播发出即视为启动完成。
