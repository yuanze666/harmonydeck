# HarmonyDeck

**把 HarmonyOS 手机投到 Apple Silicon Mac，并用鼠标直接操作。**

原生 SwiftUI 控制台 · 60fps H.264 画面 · 实时触摸/拖动/双指滚动 · 简约模式

![HarmonyDeck 主界面](docs/images/main.jpg)

> 截图使用内置「演示模式」生成：没有真实手机画面、没有真实 IP。文档中的地址统一使用保留测试网段 `192.0.2.10`，不要照抄成你的设备地址。

> **项目定位**：这是一个面向开发者/高级用户的调试工具，不是开箱即用的消费级「手机管家」。首次使用需要安装 DevEco Studio、开启手机开发者模式并授权 USB 调试。详见下方[当前限制](#当前限制先读)。

---

## 目录

- [它是什么](#它是什么)
- [截图](#截图)
- [快速开始](#快速开始)
- [日常操作](#日常操作)
- [工作原理](#工作原理)
- [兼容性与已知限制](#兼容性与已知限制)
- [隐私与安全](#隐私与安全)
- [从源码构建](#从源码构建)
- [文档](#文档)
- [License](#license)

---

## 它是什么

HarmonyDeck 在 Mac 上启动一条 H.264 投屏链路，把华为 HarmonyOS 手机画面显示在一个接近手机比例的窗口里；鼠标按下、拖动、松开会被转换成手机上的触摸事件。

| 能力 | 状态 | 说明 |
|---|---|---|
| USB / 无线 / 手机热点 | ✅ / 🟡 | USB 最稳；Wi-Fi 和热点可用，但 60fps 受链路影响 |
| 60fps H.264 实时画面 | ✅ | 复用 DevEco 自带 HOScrcpy 组件；无截图降级 |
| 单击 / 长按 / 拖动 | ✅ | 按下即发 `touchDown`，拖动实时 `touchMove` |
| 双指滚动 | ✅ | 光标进入手机画面即可滚动；停手 120ms 抬起 |
| 返回 / 桌面 / 多任务 / 音量 / 电源 / 唤醒 | ✅ | `uinput -K` |
| 中文文本输入 | ✅ | `uitest uiInput inputText` |
| 简约模式 | ✅ | 只保留手机、原生标题栏和两侧悬浮按键 |
| 音频 | ❌ | 当前只有视频，没有声音 |
| 多设备同屏 | ⏳ | 当前一次一个设备，可切换 |
| 绕过锁屏 / 未授权控制 | ❌ | 不做，也不打算做 |

---

## 截图

### 主界面

左侧是设备/无线连接/演示模式；中间是手机画面；底部是常用按键和文字输入。

![主界面](docs/images/main.jpg)

### 连接区

![连接区](docs/images/sidebar.png)

### HDC 路径

首次启动如果找不到 `hdc`，点左下角「更换」手动选择。

![HDC 路径](docs/images/hdc-path.png)

### 简约模式

只显示手机本体、原生 macOS 标题栏和两侧悬浮侧键；`⌘⇧M` / `Esc` 退出。

![简约模式](docs/images/simple.jpg)

### 手机开发者模式示意

不是真机截图；不同 HarmonyOS 版本菜单名可能略有差异。

![手机开发者模式示意](docs/images/phone-dev-mode.png)

---

## 快速开始

> 完整图文步骤（含授权、HDC 选择、无线连接和首次验证）见 **[docs/INSTALL.md](docs/INSTALL.md)**。

### 1. 准备 Mac

- Apple Silicon（M1/M2/M3/M4）
- macOS 14+
- 安装 [DevEco Studio](https://developer.huawei.com/consumer/cn/deveco-studio/)（提供 `hdc`、HOScrcpy 和 Java 运行时）
- 如果 `java -version` 不可用，安装 JDK 17（Temurin/Zulu 均可）

### 2. 准备手机

1. 设置 → 关于本机 → 软件版本，连续点击 7 次。
2. 设置 → 系统和更新 → 开发人员选项 → 打开 **USB 调试**。
3. USB 连接 Mac，手机弹窗点 **允许**，建议勾选「始终允许」。

### 3. 安装 HarmonyDeck

从 Releases 下载 `HarmonyDeck-*.zip`，解压后把 `HarmonyDeck.app` 拖进「应用程序」。

未公证的 ad-hoc 签名 App 首次打开可能被 Gatekeeper 拦截：

- 右键 App → **打开**；
- 或系统设置 → 隐私与安全性 → **仍要打开**。

### 4. 首次启动

1. App 会优先找 USB 设备；
2. 如果没找到 `hdc`，按[截图](#hdc-路径)点「更换」选择 DevEco 的 `hdc`；
3. 选择设备，等待 `60fps H.264 已启动`；
4. 鼠标点一下手机画面，确认能操作。

没有手机时，打开左下角「演示模式」可以先看界面；演示模式不会连接真实设备。

---

## 日常操作

- **单击** = 轻触手机。
- **按住 ≥ 0.55s** = 长按。
- **拖动** = 按下立即 `touchDown`，拖动中约 60Hz 发送 `touchMove`，松开 `touchUp`；竖向快速甩动会追加短惯性尾，左右滑动立即抬起。
- **双指滚动 / 滚轮** = 光标在手机画面内时上下滚动；滚动中实时 `touchMove`，停手 120ms 后 `touchUp`。
- **底部按键** = 返回、桌面、多任务、音量 ±、电源、唤醒。
- **文字输入** = 先轻触手机上的输入框，再在底部输入框打字，回车发送。
- **暂停 / 继续** = 顶部按钮；暂停只停止画面，不退出 App。
- **保存画面** = 保存当前 H.264 帧到本地。
- **简约模式** = 顶部「简约模式」或 `⌘⇧M` 进入，退出按钮 / `⌘⇧M` / `Esc` 返回。

更完整的交互说明见 **[docs/USAGE.md](docs/USAGE.md)**。

---

## 工作原理

```text
Mac                                              HarmonyOS 手机
┌──────────────────────────────────┐            ┌───────────────────────────┐
│ SwiftUI 界面                     │            │ uitest 视频扩展 daemon     │
│  ├─ hdc list targets             │  USB/TCP   │  └─ HOScrcpy H.264 编码    │
│  ├─ hdc fport → gRPC socket      │◄──────────►│                           │
│  ├─ HosStream.java → Annex B     │            │ uitest agent              │
│  ├─ AVSampleBufferDisplayLayer   │            │  └─ touchDown/Move/Up     │
│  └─ 鼠标 → D/M/U                 │            │ uinput -K → 系统按键       │
└──────────────────────────────────┘            └───────────────────────────┘
```

- 视频：DevEco 自带 `hosScrcpy-1.0.20-beta.jar` + `libscrcpy_server_unix_6.8.z.so` → gRPC → H.264 Annex B → VideoToolbox。
- 触摸：`HosStream.java` 通过 stdin 接收 `D/M/U x y`，转成 agent JSON-RPC 的 `Gestures` 调用。
- **没有截图轮询模式**：H.264 启动失败时显示错误并支持重试，不会退回 20fps 截图。

更细的协议、帧率和输入时序见 **[docs/技术方案.md](docs/技术方案.md)**。

---

## 兼容性与已知限制

**已实测**：HarmonyOS 7 / HarmonyOS 7.0.0.111 / API 26 / 1320×2848 / 60Hz。

- USB 下 60fps H.264、实时拖动、双指滚动、中文输入可用。
- Wi-Fi / 手机热点下 H.264 可用，但平均帧率会受 2.4GHz、干扰、省电策略影响；追求稳定 60fps 请用 USB 或 5GHz。
- 需要 DevEco Studio 26+ 的 HOScrcpy 组件；组件升级/移动后可能需要适配。
- 需要 Java；优先用 `/usr/bin/java`，否则用 DevEco 自带 JBR。
- 银行、DRM、部分系统设置页会黑屏，这是系统安全限制。
- 手机发热/耗电会增加；可暂停画面。
- App 未公证、ad-hoc 签名；不适合上架分发。
- 不采集音频；一次只保持一路设备画面。
- **必须有开发者模式/USB 调试**：普通第三方应用不能全局注入触摸，这是 HarmonyOS 的平台边界。

---

## 隐私与安全

- 不包含遥测、账号上传、远程中继或隐藏驻留。
- 画面只在 Mac 本地解码；只有点「保存画面」时才落盘。
- 日志可能包含设备序列号、无线地址、HDC 路径。**分享日志前请先脱敏**。
- 本项目不重新分发 `hdc`、`hosScrcpy.jar`、`libscrcpy_server_unix_6.8.z.so`；它们来自用户本机安装的 DevEco Studio，权利归华为/OpenHarmony。
- 只用于你本人拥有或已获得明确授权的设备；不绕过锁屏、账号或系统权限。

更多见 **[SECURITY.md](SECURITY.md)**。

---

## 从源码构建

要求：Apple Silicon、macOS 14+、Swift 6 工具链（Xcode 16+ 或 Command Line Tools）、DevEco Studio 26+。

```bash
git clone <你的仓库地址> harmonydeck
cd harmonydeck
swift build
swift run

# 打包 .app + zip
./scripts/build-app.sh
open dist/HarmonyDeck.app
```

产物：

```text
dist/HarmonyDeck.app
dist/HarmonyDeck-0.1.0-macos-arm64.zip
```

自检：

```bash
swift run HarmonyDeck --self-test
```

开发参数：

| 参数 | 作用 |
|---|---|
| `--mock` | 演示模式，不连接真机 |
| `--simple` | 启动即简约模式 |
| `--self-test` | 无头自检 |
| `--export-ui <png>` | 导出界面设计图（可加 `--simple`） |
| `--capture-window <png>` | 2 秒后抓取窗口并退出 |
| `--hdc <path>` | 指定本次使用的 hdc |
| `--h264-debug` | 把当前 H.264 帧写到 `/tmp/h264-frame.png` |

---

## 文档

- [安装与首次连接（详细图文）](docs/INSTALL.md)
- [日常使用与手势](docs/USAGE.md)
- [故障排查](docs/TROUBLESHOOTING.md)
- [技术方案 / 协议细节](docs/技术方案.md)
- [安全与隐私](SECURITY.md)
- [贡献指南](CONTRIBUTING.md)

---

## License

代码使用 [MIT License](LICENSE)。

Huawei DevEco Studio、`hdc`、HOScrcpy、`uitest` 及其动态库不包含在本仓库中，相关权利归华为/OpenHarmony 所有。使用前请遵守对应许可和当地法律。
