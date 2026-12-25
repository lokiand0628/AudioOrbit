# 更新记录

## 0.6.0 (build 30) · 2026-12-26

### 修复

- 所有应用在开始播放时锚定播放窗口，修复 Helium / Chrome / Chromium / Electron / Firefox 等多窗口应用点击另一个窗口时音频被焦点带走的问题。
- 非 Safari 窗口优先使用 Core Graphics 窗口编号作为唯一标识，避免重复 AXIdentifier 冲突。
- 新播放会话重新锚定；锚定窗口消失时自动释放；右键手动跟随前台窗口对所有自动路由可用。
- Safari 保留 renderer PID 追踪，行为不变。

### 新增

- 简体中文界面（195 个本地化键 + InfoPlist 权限提示），跟随系统语言。
- ZQuant Workbench 设计系统适配（浅色/深色 token）。
- 菜单栏「GitHub Releases…」入口与关于页分支说明。

### 变更

- 移除 Sparkle 自动更新、上游 appcast 与 EdDSA 公钥；改由本仓库 GitHub Releases 分发。
- CI 增加每次提交的 ad-hoc 构建与产物上传，`v*` 标签自动创建 Release。
- Bundle ID 保持 `me.snowzjx.AudioOrbit` 以兼容原有配置；由于 ad-hoc 签名，覆盖安装后需重新授予辅助功能与系统音频权限。
