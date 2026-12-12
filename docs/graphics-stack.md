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
