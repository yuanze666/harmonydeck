# 贡献指南

感谢你愿意改进 HarmonyDeck。这个项目依赖真实设备/系统组件，提交前请先看下面的约束。

## 1. 开发环境

- Apple Silicon Mac，macOS 14+
- Xcode 16+ 或同版本 Command Line Tools
- DevEco Studio 26+（提供 `hdc`、HOScrcpy、Java）
- 一台已开启开发者模式的 HarmonyOS 手机

```bash
git clone <仓库地址> harmonydeck
cd harmonydeck
swift build
swift run
```

## 2. 代码结构

```text
Sources/HarmonyDeck/
  App.swift              入口 / CLI 参数
  ContentView.swift      主布局、窗口行为、简约模式切换
  Chrome.swift           侧栏、顶栏、底部控制台
  DeckModel.swift        设备、H.264、输入、日志、演示模式
  ScreenView.swift       手机画面、鼠标捕获、侧键
  H264Stream.swift       Java 桥、H.264 解码、触摸队列
  HDC.swift              hdc 发现 / 连接 / 自愈
  SimplePanels.swift     简约模式悬浮面板
  MockPhone.swift        演示模式
  PreviewExport.swift    文档截图渲染
bridge/HosStream.java    gRPC / agent 桥
docs/                    教程、技术方案、截图
```

## 3. 提交前检查

```bash
swift build
swift run HarmonyDeck --self-test
./scripts/build-app.sh
```

- 不要提交 `.build/`、`dist/`、`*.zip`、`*.class`、`*.log`。
- 不要提交真实手机截图、真实 IP、设备序列号、账号信息。
- 文档截图使用 `--mock` / `--export-ui` 生成；示例 IP 使用 `192.0.2.10`。
- 改变输入行为时，至少验证：单击、长按、拖动、水平滑动、双指滚动、底部 Home。
- 改变窗口行为时，至少验证：普通模式、简约模式、原生标题栏拖动、最小化/恢复。
- 不要添加会在用户设备上自动重启、清数据、删除文件或提权的脚本。

## 4. 代码风格

- SwiftUI 状态放 `DeckModel`，视图只做呈现和事件转发。
- 所有输入进入 `H264StreamController.inputQueue` 串行执行，保证 D/M/U 顺序。
- 新增日志使用 `log(.info/.success/.command/.error, ...)`，不要打印未脱敏的设备信息。
- 不要在 `mouseDown`/`mouseDragged` 里同步等待 hdc；会卡主线程。
- 触摸坐标系以手机原生像素为准；视图坐标转换统一走 `location(of:)`。

## 5. 文档贡献

- 教程类放 `docs/INSTALL.md`、`docs/USAGE.md`、`docs/TROUBLESHOOTING.md`。
- 协议/架构放 `docs/技术方案.md`。
- 截图放 `docs/images/`，文件名小写、短横线。
- 图片必须来自演示模式或已脱敏；手机设置页用示意图并标注。
- 更新 README 的截图/链接后，检查所有相对路径能打开。

## 6. 提交信息

建议使用：

```text
feat: 新增简约模式
fix: 修复双指滚动路由
perf: 点击优先取消惯性尾
docs: 增加安装图文教程
```

一次提交只做一件事；不要把重构、功能、文档混在一个巨大提交里。

## 7. 隐私与安全

- 不提交任何真实设备数据；
- 不添加遥测/上传；
- 不重新分发华为 DevEco 组件；
- 安全漏洞走私密 Security Advisory，不要公开贴未脱敏日志。
