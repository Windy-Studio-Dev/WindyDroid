# 参与贡献

感谢你对 WindyDroid 的关注。

## 仓库定位

本仓库只包含 **AOSP 的定制源码与配置**（设备树、补丁、清单、品牌资源）。
系统镜像的构建产物发布在 GitHub Releases，不入库。

## 提交前

1. 改动设备树后，至少保证 `device/easydroid/easydroid_x86_64/` 下的
   `AndroidProducts.mk` / `BoardConfig.mk` / `*.mk` 能被 Soong 正常解析。
2. 补丁请写成 `patches/*.json`（`find` / `replace` 结构，幂等），
   由 `scripts/easydroid_aosp.py patch` 应用，不要直接改 AOSP 源码。
3. 不要在仓库里放镜像、转译层二进制或任何专有组件。

## 提交信息

使用 Conventional Commits 风格：

```
feat(crosvm): ...
fix(sepolicy): ...
docs: ...
```

## 分支与 PR

- `main` 保持可构建。
- 功能分支命名 `feat/<topic>`、修复分支 `fix/<topic>`。
- PR 描述里写清楚：改了什么、为什么、怎么验证。

## 许可证

提交即表示同意以 Apache-2.0 授权你的贡献。
