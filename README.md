# CodexQ

<p align="center">
  <strong>不用打开额外页面，一眼看清使用额度还能用多久。</strong>
</p>

<p align="center">
  <a href="README.en.md">English</a> ·
  <a href="https://github.com/jedidevlab/CodexQ/releases/latest">下载最新版</a>
</p>

CodexQ 是一款原生 macOS 菜单栏工具。它读取 ChatGPT 桌面端的使用额度与 Token 活动，在浮动面板中显示当前额度周期、套餐类型、剩余额度和预计耗尽时间。Plus、Pro 与 Business 的额度正逐步在 ChatGPT 和 Codex 间共享，具体以账号的“设置 → 用量”为准。

## 当前版本：v1.2.4 — **适配月额度与 Pro 套餐**

本版本支持按接口返回的 5 小时、周或月额度周期展示，并更新 Pro 套餐标题。Token 活动仍按接口返回的账号级日数据展示。

## 一眼掌握使用节奏

- **额度进度**：按账号返回的额度周期查看 5 小时、周或月限额；有周限额但没有 5 小时窗口时显示“无限制”。
- **套餐识别**：根据 app-server 返回的套餐类型显示名称；无法确认 Pro 具体档位时显示“Pro”。
- **耗尽预测**：根据当前使用节奏判断额度是否够用，并显示预计耗尽时间。
- **Token 活动**：查看按弹窗宽度自动扩展的每日热力图、最近完整日与累计 Token 用量。
- **清晰配色**：热力图采用灰色底格与四级柔和蓝色，在浅色与深色外观下保持清晰可辨。
- **历史分析**：点击 `Token 活动` 标题打开统计窗口，可按日、月、年、订阅周期、累计或自定义范围查看 Token 趋势。
- **可靠刷新**：额度与 Token 活动共用一次 app-server 会话；短暂刷新失败时保留上次成功数据并明确提示。
- **及时提醒**：支持自动刷新、登录时启动，以及 20% / 10% / 5% 额度预警。
- **原生体验**：使用 SwiftUI 与 AppKit 构建，常驻菜单栏，不打断当前工作。

## 下载与安装

从 [GitHub Releases](https://github.com/jedidevlab/CodexQ/releases/latest) 下载与你的 Mac 匹配的安装包：

| Mac | 安装包 |
| --- | --- |
| Apple Silicon | `CodexQ-1.2.4-arm64.zip` |
| Intel | `CodexQ-1.2.4-x86_64.zip` |

解压后，将 `CodexQ.app` 移入“应用程序”文件夹。

> 安装包沿用 ad-hoc 签名，无需 Apple 开发者账号，也未经过 notarization 公证。因此首次打开时可能被 macOS 拦截。

如果首次打开时被 macOS 拦截，请先尝试打开一次，再前往“系统设置”→“隐私与安全”，点击“仍要打开”并确认。仅当安装包来自本仓库的官方 Release 且你信任其来源时这样操作。参见 [Apple 官方说明](https://support.apple.com/zh-cn/102445)。

## 使用条件

- Apple Silicon 或 Intel Mac
- macOS 14 或更新版本
- 已安装 ChatGPT app，支持 `/Applications` 或 `~/Applications`（同时兼容旧版 Codex app）
- 本地构建需要 Swift 6 工具链

## Token 历史数据说明

- Token 活动来自账号级 app-server 日数据；历史可用范围取决于服务端保留的每日覆盖。Token 活动数值不等同于额度消耗百分比。
- CodexQ 不再使用积分、额度百分比或模型名称推算 Token，也不再扫描本机会话来估算 API 成本。
- 旧版产生的成本历史与同步设置保留在原位置，但本版本不再读取、展示或更新它们。

## 本地运行

```bash
./script/build_and_run.sh
```

验证 app 是否成功启动：

```bash
./script/build_and_run.sh --verify
```

运行测试：

```bash
swift test
```

<details>
<summary><strong>维护者：打包 Release</strong></summary>

<br>

生成 ad-hoc 签名的安装包：

```bash
./script/package_release.sh 1.2.4 arm64
./script/package_release.sh 1.2.4 x86_64
```

发布并核对 GitHub Release 后，在维护者的 Mac 上安装本机架构的安装包：

```bash
./script/install_release.sh "dist/CodexQ-1.2.4-$(uname -m).zip"
```

安装脚本会验证版本、架构和签名，关闭旧进程，替换应用包并启动新版本；如启动失败，会恢复旧应用。用户设置和历史记录不会删除。

生成文件位于：

```text
dist/CodexQ-1.2.4-arm64.zip
dist/CodexQ-1.2.4-x86_64.zip
```

开发运行脚本会在 `dist/CodexQ.app` 生成本地 `.app` bundle；构建产物不会提交到 Git。

</details>
