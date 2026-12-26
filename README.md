# AudioOrbit

[English](README.en.md)

AudioOrbit 是一个 macOS 菜单栏小工具：它把每个应用的音频发送到「该应用窗口所在显示器」对应的输出设备，让多台显示器可以各用各的扬声器/耳机，而不需要反复切换系统默认输出。

本项目基于 [snowzjx/AudioOrbit](https://github.com/snowzjx/AudioOrbit) 0.5.5，在其基础上做了下面这些主要改动。

---

## 我们主要改了什么

### 1. 修复多窗口应用的音频跟随（核心功能）

**原来的问题：**

AudioOrbit 只有 Safari 和部分 WebKit 辅助进程能通过「渲染进程 PID」锚定播放窗口。Helium、Chrome/Chromium、Electron 应用、Firefox 以及普通多窗口原生应用没有这个字段，导致它们实际上从未真正锚定播放窗口——每次刷新都回退到「当前前台窗口」。

**典型场景：**

1. 笔记本外接 LG 显示器，两边各有一个 Helium 窗口；
2. 在 LG 显示器上的 Helium 窗口播放 B 站视频；
3. 把光标移回笔记本，点击内屏上的另一个 Helium 窗口浏览网页。

修改前：虽然视频还在 LG 上播放，音频却会跟着焦点切到笔记本内置扬声器。  
修改后：音频继续留在 LG 显示器对应的输出；点击同一应用的其他窗口不会抢走声音。真正把播放窗口拖到另一台显示器时，音频仍会跟着窗口走。

**本次做法：**

- 所有应用（不再只限 Safari/辅助进程）在开始播放时锚定播放窗口；
- Safari 保留渲染进程 PID 追踪，以继续正确处理标签页拖拽、全屏切换等场景；
- 非 Safari 应用优先用 Core Graphics 窗口编号作为唯一、稳定的窗口标识，避免某些应用所有窗口共用同一个 AX 标识符（例如 `_NS:31`）导致窗口混淆；
- 播放会话真正重新开始（静音一段时间后再次出声）时重新锚定到当前播放窗口；
- 锚定窗口关闭或消失时自动释放，下一轮重新选择；
- 右键路由 →「跟随前台窗口」现在对所有自动路由可用，可手动重新锚定。

> 说明：AudioOrbit 仍按「应用进程」路由，一个应用同一时间只能走一个输出。同一应用多个窗口同时播放不同内容时，无法分别送往不同设备；本修复保证的是「播放窗口」不会因为点击同应用其他窗口而被切走。

### 2. 简体中文本地化

- 界面跟随系统语言，自动在简体中文 / English 之间切换。
- 覆盖弹出面板、引导页、设置五个标签页、菜单栏右键菜单、通知、错误/状态提示、权限说明。
- 权限提示文案通过 `InfoPlist.xcstrings` 中文化。
- 共 195 个本地化键（`AudioOrbit/Localizable.xcstrings`）。

### 3. 采用 ZQuant Workbench 视觉风格

参考 `zquant-workbench-design` 设计系统，替换原来的 Liquid Glass / 毛玻璃风格：

- 白色 / `#fafafa` 浅灰表面、1px 细线分隔、浮层才用阴影；
- 紧凑字号：11.5 / 12 / 13 / 14 / 18 / 24；
- 单一主操作蓝 `#0878d1`；
- 20 / 26 / 32pt 控件高度，8 / 12 / 16pt 间距；
- 同时提供深色模式 token。

### 4. 独立分发，避免被上游自动更新覆盖

- 移除 Sparkle 依赖、上游 appcast 地址与 EdDSA 公钥；
- 不再后台检查更新，本构建不会被上游版本替换；
- 更新改为通过本仓库的 GitHub Releases 手动下载；
- 菜单栏右键新增「GitHub Releases…」，设置 → 关于页提供 Releases 链接。

---

## 与原版的关系

- 基于 `snowzjx/AudioOrbit` v0.5.5（build 29）修改，版本号为 `0.6.1 (31)`。
- 为保留原有配置与显示器映射，Bundle ID 继续使用 `me.snowzjx.AudioOrbit`。
- 本分支构建为 **ad-hoc 签名、未公证**（没有 Apple Developer ID 证书），首次打开可能需要右键 → 打开。
- 签名身份与上游 Developer ID 不同，从上游版切换过来后需要重新授权：

  1. 打开「系统设置 → 隐私与安全性 → 辅助功能」；
  2. 删除旧的 AudioOrbit 条目，再重新添加 `/Applications/AudioOrbit.app` 并打开开关；
  3. 首次开始路由时按提示允许「屏幕与系统音频录制」；
  4. 在菜单栏面板中重新启用「跟随窗口」。

  如果界面仍显示未授权，重新打开一次应用或点击设置中的「重新检查」。

---

## 安装

1. 前往 [GitHub Releases](https://github.com/lokiand0628/AudioOrbit/releases) 下载最新的 `AudioOrbit-macOS.zip`（可对照 `.sha256` 校验）。
2. 解压后把 `AudioOrbit.app` 拖入「应用程序」。
3. 打开应用，按上一节完成辅助功能与系统音频授权。
4. 在设置 → 显示器中，为每台显示器选择对应的音频输出。
5. 从菜单栏启用 AudioOrbit，在任意应用中播放声音即可。

系统要求：macOS 14.2 或更高版本。

---

## 本地 CI（默认方式）

日常校验、测试、打包与发布都在本地完成，不依赖 GitHub Actions 额度；`.github/workflows/ci.yml` 仅保留手动 `workflow_dispatch` 备用，不会在 push/tag 时自动运行。

```sh
# 一键本地 CI：密钥扫描 + Python 工具测试 + Swift 单元测试 + Release 构建 + 校验 + ZIP/SHA-256
bash scripts/local_ci.sh

# 只跑测试 / 只构建
bash scripts/local_ci.sh --tests-only
bash scripts/local_ci.sh --build-only

# 构建并替换 /Applications/AudioOrbit.app 后重启
bash scripts/local_ci.sh --install

# 用 build/AudioOrbit.app 发布当前版本（创建/推送 tag + GitHub Release）
bash scripts/publish-release.sh
```

- 启用提交前检查（已在本仓库配置）：
  ```sh
  git config core.hooksPath .githooks
  ```
  之后 `git push` 会自动运行 `scripts/local_ci.sh`；临时跳过用 `SKIP_LOCAL_CI=1 git push`。
- 本机有完整 Xcode 时，脚本使用 `xcodebuild test/build`；只有 Command Line Tools 时，脚本会回退到 `swiftc + clang + XCTest shim` 在本地完成同样的 82 个单元测试和 Release 构建。
- 本地回退构建使用 `AudioOrbit/Platform/SwiftUICompat.swift` 的 `ZQState` 别名绕过 Command Line Tools 缺少 `SwiftUIMacros` 插件的问题，并使用 `Config/Resources/AppIcon.icns`。
- 本地构建统一使用稳定的 ad-hoc designated requirement（`identifier + AudioOrbitLocalDevelopmentIdentity`），覆盖升级不丢辅助功能授权。
- 其它原有脚本仍可使用：`scripts/build-release.sh` 等价于 `local_ci.sh --build-only`。

系统要求：macOS 14.2 或更高版本。

## 目录与文档

- [English README](README.en.md)
- [架构说明](docs/ARCHITECTURE.md)
- [产品规范](PROJECT_SPEC.md)
- [自动化显示跟随测试设计](docs/AUTOMATED_TESTING.md)
- [更新记录](CHANGELOG.md)

## 致谢

原项目 [AudioOrbit](https://github.com/snowzjx/AudioOrbit) 由 Junxue Zhang（snowzjx）开发。本仓库基于原项目修改，主要改动为多窗口音频跟随修复、中文本地化与 ZQuant Workbench 界面风格。
