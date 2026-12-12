# HarmonyDeck

**在 Apple Silicon Mac 上投屏并控制 HarmonyOS 7 华为手机。**  
原生 SwiftUI + **60fps H.264 流畅模式**（复用 DevEco Studio 自带的 HOScrcpy 组件）。截图取帧模式已移除：启动即 H.264，失败时提示错误并支持重试，不再降级到慢速截图。

![HarmonyDeck 界面预览](docs/preview.png)

> 仅用于你本人拥有或已获得明确授权的设备。它需要手机开启开发者模式并手动授权调试，不绕过锁屏、账号或系统权限。

> **当前状态（2026-11）**：60fps H.264 投屏 + uitest 输入已可用，但仍依赖 DevEco 自带的 HOScrcpy 组件；鼠标拖动和双指滚轮已改为按下/移动/抬起实时发送，输入回执约 10–30ms，继续优化端到端跟手性。
> **独立 HAP 方案（不依赖 DevEco）已评估，暂缓**：HarmonyOS 不允许普通第三方应用全局注入触摸，去掉开发者模式需要系统签名/华为合作；本轮不安装 HAP、不写入手机。

---

## 1. 它能做什么

| 能力 | 状态 | 说明 |
|---|---|---|
| USB 连接 / 自动发现设备 | ✅ | `hdc list targets -v` |
| 无线连接 | 🟡 | hdc TCP 可连通；Wi-Fi H.264 可用，60fps 取决于链路质量 |
| 实时画面 | ✅ | **60fps H.264**，无截图回退 |
| 单击 / 长按 / 拖动 | ✅ | 走 uitest agent（约 10–30ms）；按下/移动/抬起实时发送；水平滑动不追加惯性尾 |
| 返回 / 桌面 / 多任务 / 音量 / 电源 / 唤醒 | ✅ | `uinput -K`，回退 `uitest keyEvent` |
| 中文文本输入 | ✅ | `uitest uiInput inputText/text` |
| 滚轮上下滑 | ✅ | 双指/滚轮实时 `touchDown → Move* → Up`，不再等 90ms 合并 |
| 保持 Mac 不休眠、长时间会话 | ✅ | 无时长限制，流式中持有 `beginActivity` |
| 设备信息 / 保存画面 / 诊断日志 | ✅ | 全部本地完成；保存的是当前 H.264 帧 |
| 简约模式 | ✅ | 原生标题栏可拖动，窗口宽度与手机一致；两侧按键独立悬浮；最小化自动隐藏 |
| 演示模式（无手机） | ✅ | 本地渲染的 HarmonyOS 风格界面 |
| 60 fps H.264 视频流 | ✅ | 真机实测 60.0–60.5 fps；需 DevEco 的 HOScrcpy 组件 |
| 音频 | ❌ | 当前不采集手机声音 |
| 多设备同时投屏 | ⏳ | 当前一次一个设备，可切换 |
| 绕过锁屏 / 未授权控制 | ❌ | 不做，也不打算做 |

「无限控制」在这里的含义是：**没有试用时长、没有会话上限，可长时间连续操作**；不是绕过系统安全边界的「无限权限」。

---

## 2. 快速开始

### 手机侧

1. 设置 → 关于手机 → 连续点击「版本号」7 次，开启开发者模式。
2. 设置 → 系统和更新 → 开发人员选项 → 打开 **USB 调试**。
3. 数据线连接 Mac；手机弹出「允许 USB 调试」时点 **允许**（建议勾选「始终允许」）。
4. 若用无线：开发人员选项 → **无线调试**，记下 IP 与端口，保持手机和 Mac 在同一局域网。

### Mac 侧

要求：Apple Silicon、macOS 14+、Swift 6 工具链（Xcode 16+ 或同版本 Command Line Tools）、**DevEco Studio 26+**（提供 `hdc`，以及 60fps 模式依赖的 `screen-mirroring/hosScrcpy-1.0.20-beta.jar`）。60fps 模式还需要 Java（`/usr/bin/java` 或 DevEco 自带 JBR）。

```bash
# 开发运行
cd harmonydeck
swift run

# 或构建可双击的 .app
./scripts/build-app.sh
open dist/HarmonyDeck.app
```

首次启动会自动在以下位置寻找 `hdc`：

```
/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony/toolchains/hdc
~/Library/Huawei/Sdk/*/openharmony/toolchains/hdc
/opt/homebrew/bin/hdc
$PATH 中的 hdc
```

找不到时，点界面左下角「更换」手动选择。App 不内置 `hdc`，因为它属于华为 DevEco 工具链。

> 若 macOS 提示「无法验证开发者」：右键 App → 打开；或 `xattr -dr com.apple.quarantine dist/HarmonyDeck.app`。

---

## 3. 操作方式

- **单击画面** = 轻触手机。
- **按住不动 ≥ 0.55 s** = 长按。
- **拖动** = 按下立即 `touchDown`，拖动中约 60Hz 发送 `touchMove`，松开 `touchUp`；竖向快速甩动追加一小段衰减尾；左右滑动直接抬起，不再追加尾段；慢拖保持 1:1。
- **滚轮 / 触控板双指** = 上下滑动；按下即 touchDown，滚动中实时 touchMove，停手 120ms 后 touchUp。
- **底部按键** = 返回、桌面、多任务、音量 ±、电源、唤醒。
- **简约模式** = 顶部「简约模式」或 ⌘⇧M 进入；窗口收缩到手机宽度，保留原生 macOS 标题栏可拖动，两侧按键以独立悬浮面板显示；退出按钮悬浮在手机右上角；最小化时侧键自动隐藏，恢复后重新出现；退出按钮 / ⌘⇧M / Esc 返回完整界面。
- **文字输入**：先轻触手机上的输入框，再在 Mac 底部输入框打字，回车发送。
- 顶部可暂停/继续画面、保存当前帧、查看设备信息。

---

## 4. 工作原理

```
┌──────────────────────── Mac ────────────────────────┐
│ HarmonyDeck (SwiftUI)                               │
│   ├─ hdc list targets -v          → 设备发现         │
│   ├─ hdc fport ──► scrcpy_grpc_socket (H.264)       │
│   ├─ HosStream.java ── gRPC 取流 / 心跳 IDR          │
│   ├─ AVSampleBufferDisplayLayer → 60fps 画面         │
│   ├─ agent D+20ms+U（轻触）/ D-M-U（滑动）           │
│   └─ hdc -t <sn> shell "uinput -K -d 2 -u 2"        │
└─────────────────────────┬───────────────────────────┘
                          │ USB / TCP
┌─────────────────────────▼───────────────────────────┐
│ HarmonyOS 手机                                      │
│   uitest 视频扩展 daemon ── H.264 编码               │
│   uinput ── 触摸 / 按键 / 唤醒                       │
└─────────────────────────────────────────────────────┘
```

### 唯一模式：60fps H.264

App 连接成功后自动启动 H.264 流；没有截图取帧循环，也没有 20fps 兼容模式：

```
DevEco 自带 hosScrcpy.jar + libscrcpy_server_unix_6.8.z.so
        │  hdc 推送 .so / 启动 uitest daemon / fport
        ▼
HosStream.java  ── gRPC onStart ──►  H.264 Annex B
        │  长度前缀 + 心跳 IDR
        ▼
AVSampleBufferDisplayLayer (VideoToolbox)  →  60fps 画面
```

- 服务器以 `-frameRate 120` 启动，HOScrcpy 的 `frameRefreshInterval` 变成 1，实测 **60.0–60.5 fps**。
- 静态画面时 HOScrcpy 不推流，Java 桥每 1 秒请求一次 IDR 保活；点击/滑动时自然满帧。
- 鼠标控制：按下立即走 agent 的 `touchDown`，拖动中约 60Hz 发送 `touchMove`，松开 `touchUp`；竖向快速甩动追加短衰减尾，左右滑动直接抬起；慢拖保持 1:1。底部上滑单独处理为短 Home 手势，避免进入多任务。注意：`uinput -T -m` 只移动触点、不产生按下/抬起，HarmonyOS 会忽略，不能当滑动用。
- 需要 DevEco Studio 的组件；App **不内置**，运行时从安装目录读取。组件缺失或启动失败会显示错误并提供重试，不会回退截图。

### 输入通道

| 动作 | 主通道 | 备用通道 |
|---|---|---|
| 轻触（H.264） | agent `D x y` + 20 ms + `U x y` | `uitest uiInput click x y` |
| 滑动 | agent `touchDown → touchMove* → touchUp` | `uinput -T -g`（需 ≥1 s，慢） |
| 长按 | agent `touchDown` + 700 ms + `touchUp` | `uitest uiInput longClick x y` |
| 返回/桌面 | `uinput -K -d 2/1` | `uitest uiInput keyEvent Back/Home` |
| 多任务 | `uinput -K -d 2720` | `uitest keyEvent 2720` |
| 音量/电源 | `uinput -K -d 16/17/18` | `uitest keyEvent 16/17/Power` |
| 文本 | `uitest uiInput inputText x y '...'` | `uitest uiInput text '...'` |

命令均来自 OpenHarmony/HarmonyOS 的 UiTest 与 `uinput` 工具；按键码参考社区真机标定（见 §12）。

---

## 5. 构建与开发命令

```bash
swift build                      # Debug
swift run                        # 直接运行窗口
swift run HarmonyDeck --mock     # 启动即进入演示模式
swift run HarmonyDeck --self-test
```

| 参数 | 作用 |
|---|---|
| `--mock` | 启动进入本地演示设备 |
| `--self-test` | 无头自检：hdc 发现/版本/设备解析、假设备取帧与输入、演示交互 |
| `--export-ui <png>` | 用 ImageRenderer 导出界面设计图（2x） |
| `--capture-window <png>` | 启动后 2 秒抓取真实窗口内容并退出 |
| `--hdc <path>` | 指定本次使用的 hdc |
| `--h264-debug` | 把 60fps 已显示帧写到 `/tmp/h264-frame.png` |

构建脚本：

```bash
./scripts/build-app.sh
# 产物：
#   dist/HarmonyDeck.app
#   dist/HarmonyDeck-0.1.0-macos-arm64.zip
```

图标重建（需要 Pillow）：

```bash
python3 scripts/make_icon.py
```

---

## 6. 兼容性与已知限制

**已在真机验证（HarmonyOS 7 / HarmonyOS 7.0.0.111 / API 26 / 1320×2848）**

- USB 连接、hdc 授权、`snapshot_display`、`uitest`、`uinput` 全部可用。
- **60fps H.264 流畅模式**：真机实测 **60.0–60.5 fps**，画面正常显示；触摸走 uitest agent，回执 **4–23 ms**。
- 中文 `inputText` 约 1.8 s（走剪贴板）。
- HOScrcpy 6.9 的 `.so` 在 HarmonyOS 7.0.0.111 上因 protobuf 符号不兼容无法加载；App 固定使用可用的 **6.8** 版本。

**仍未验证 / 已知限制**

- 无线调试：当前真机的 TCP 目标一直是 `Offline`，没有连通；需要确认端口/配对方式。
- 60fps 模式依赖 DevEco Studio 26 的 `screen-mirroring/hosScrcpy-1.0.20-beta.jar` 和 Java；组件升级/移动后需要适配。
- 60fps 模式使用华为 DevEco 组件在本机运行，**不随 App 分发**；相关权利归华为。
- 其他机型、折叠屏/平板、横屏应用的坐标映射。
- 银行/DRM/相机等安全界面可能黑屏（系统限制）。
- 60fps 模式手机发热/耗电较高；可在顶部「暂停 60fps」停止，继续时重新建立 H.264 流。
- 60fps 模式会重启手机上的 `uitest` daemon，并与 DevEco Studio 的投屏/调试共用设备；同时使用可能互相影响。
- 无线也可选 TCP 目标走 H.264；App 默认优先 USB，USB 更稳。

- **必须有开发者模式**：这是调试工具，不是普通用户级远程协助。首次授权、系统升级、撤销授权后都需要重新在手机上确认。
- **安全界面会黑屏**：银行、DRM、部分系统设置页会禁止截屏；这是系统行为，无法绕过。
- **始终 60fps**：没有截图回退；暂停后画面停止，继续会重启 H.264 流。
- **输入延迟**：触摸回执 4–23 ms；按键/中文输入仍走 `uinput`/`uitest`，约 0.3–1.8 s。
- **Wi-Fi 60fps 取决于链路**：同一套 H.264 流在 Wi-Fi 下实测平均 42–54 fps，动效时接近 60，但会受 2.4GHz/干扰/省电影响；建议手机和 Mac 都连 5GHz。
- **跨公网不在范围内**：当前没有中继服务器；`hdc` 直接暴露公网有安全风险。需要异地控制时，请用 Tailscale / WireGuard 等私有网络把手机和 Mac 放进同一虚拟局域网。
- **无音频**：当前不采集手机声音。
- **多设备**：可切换设备，但同时只保持一路画面。
- **App 未公证**：ad-hoc 签名，分发到其他 Mac 需右键打开；不适合上架分发。
- **hdc 许可**：`hdc` 与设备侧 `uitest` 属于华为/OpenHarmony 组件，本项目不重新分发，只调用用户本机已安装的版本。
- **首次连接授权**：hdc 会在 `~/.harmony` 生成密钥；手机必须点「允许 USB 调试」。若一直 `Offline/Unauthorized`，先确认 `~/.harmony` 可写、撤销授权后重插。

### 安全边界

本工具**不包含**：提权、绕过锁屏、隐藏驻留、读取账号/钥匙串、上传数据、远程唤醒他人设备。所有截图和日志只留在本机（截图默认在内存，手动保存才落盘）。

---

## 7. 故障排查

先运行：

```bash
./scripts/diagnose.sh            # 只读探针
./scripts/diagnose.sh --capture  # 额外抓一张图到 /tmp
```

| 现象 | 处理 |
|---|---|
| 左下角「未找到 hdc」 | 安装 DevEco Studio，或点「更换」选择 `.../toolchains/hdc` |
| 设备列表为空 | 换数据线/接口；手机解锁；撤销授权后重新插拔；`hdc kill -r` 后重试 |
| 设备显示 `Unauthorized` | 在手机上点「允许 USB 调试」；开发者选项里「撤销 USB 调试授权」后重连 |
| 能连但画面黑 | 先点「唤醒」并解锁；确认不是银行/DRM 页面；运行 `diagnose.sh --capture` 看 `snapshot_display` 是否可用 |
| 一直 0 fps / 取帧失败 | 看日志中的 `[Fail]`；尝试 `uitest screenCap` 是否可用；HarmonyOS 7 可能调整了命令，请把 `diagnose.sh` 输出反馈 |
| 点击无反应 | 确认画面未暂停；`uitest uiInput click` 是否报错；部分系统弹窗/安全键盘会拦截注入 |
| 中文输入无效 | 先轻触输入框获得焦点；`inputText` 会按坐标点击，可能移动光标 |
| 无线连不上 | 确认 IP:端口、同一网段、Mac 防火墙；无线调试重启后端口会变 |
| App 打不开 | 右键 → 打开；或清除 quarantine；查看 `Console.app` 中 HarmonyDeck 日志 |
| 构建报 `sandbox_apply` / ModuleCache 权限 | 用 `scripts/build-app.sh`（已设置工作区内缓存并 `--disable-sandbox`） |

---

## 8. 性能预期

在 USB 3 / 近距无线的典型条件下：

| 指标 | 60fps H.264（唯一模式） |
|---|---|
| 分辨率 | 手机原生 1320×2848 |
| 帧率 | **60.0–60.5 fps**（动效时） |
| 画面延迟 | 低（本地 H.264 解码） |
| 点击延迟 | **4–23 ms**（agent） |
| 中文输入 | **~1.8 s** |
| 手机发热/耗电 | 较高 |
| 依赖 | DevEco HOScrcpy 组件 + Java |

---

## 9. 60fps 实现与替代方案

当前 60fps 模式复用 **DevEco Studio 自带的 HOScrcpy 组件**（本机运行，不分发）：

```
DevEco hosScrcpy.jar ── 推送 libscrcpy_server_unix_6.8.z.so
        │ uitest start-daemon -frameRate 120 → frameRefreshInterval=1
        │ hdc fport tcp:<local> localabstract:scrcpy_grpc_socket
        ▼
HosStream.java ── gRPC ScrcpyService/onStart ──► Annex B H.264
        │ 心跳 onRequestIDRFrame（静态画面保活）
        ▼
AVSampleBufferDisplayLayer / VideoToolbox → 60fps
```

- 6.9 的 `.so` 在 HarmonyOS 7.0.0.111 上因 protobuf ABI 不兼容无法加载，6.8 可用。
- 该组件属于华为，**没有再分发授权**，App 只在运行时读取本机 DevEco 安装目录；组件缺失会直接报错并支持重试。
- 完全自有、可分发的 60fps 替代方案仍是自研 HAP：`AVScreenCapture` → H.264 → `hdc fport` → VideoToolbox。需要 DevEco 自动签名（华为账号）和解决后台保活，工作量更大。

截图轮询已移除；应用只保留 H.264 流。实现细节见 [技术方案](docs/技术方案.md)。

---

## 10. 项目结构

```
harmonydeck/
├── Package.swift
├── Sources/HarmonyDeck/
│   ├── App.swift              # App 入口、窗口、自捕获
│   ├── ContentView.swift      # 三栏布局
│   ├── Chrome.swift           # 侧栏 / 顶栏 / 控制条 / 信息面板
│   ├── ScreenView.swift       # 手机画框、鼠标事件、坐标映射
│   ├── DeckModel.swift        # 连接、投屏循环、指令队列、日志
│   ├── H264Stream.swift       # H.264 解码 / 60fps Java 桥
│   ├── HDC.swift              # hdc 进程封装、设备解析、超时/取消
│   ├── MockPhone.swift        # 本地演示设备（Core Graphics 绘制）
│   ├── Models.swift
│   ├── Theme.swift
│   ├── PreviewExport.swift    # ImageRenderer 导出
│   └── SelfTest.swift         # 无头自检
├── Resources/
│   ├── Info.plist
│   └── AppIcon.icns
├── bridge/                   # HosStream.java / .class（本地 60fps 桥）
├── scripts/
│   ├── build-app.sh
│   ├── diagnose.sh
│   ├── fake-hdc            # 集成测试用假 hdc
│   ├── fixtures/           # 假设备截图
│   └── make_icon.py
├── docs/
│   ├── preview.png
│   └── 技术方案.md
└── export/                    # 开发期截图（可删）
```

---

## 11. 已验证 / 未验证

**已验证（本机 macOS 27.2 / Swift 6.4 / Apple Silicon）**

- `swift build`、`.app` 打包、ad-hoc 签名。
- `hdc 3.2.0f` 自动发现、USB 授权、`snapshot_display`（`.jpeg`）、`uitest 7.0.0.1`、`uinput`。
- 真机 `HarmonyOS 7 / 7.0.0.111 / API 26 / 1320×2848`：**60fps H.264 画面**、agent 触摸/实时拖动、中文 `inputText`。
- 60fps H.264：Java 桥 + HOScrcpy 6.8 服务 + gRPC + VideoToolbox，实测 **60.0–60.5 fps**；静态画面用 IDR 心跳保活。
- 无设备空状态、演示模式、界面渲染、窗口截图。
- `--self-test`：假设备取帧/输入、演示设备状态机。
- `scripts/diagnose.sh --capture`：完整只读探针 + 截图。

**未验证**

- 无线调试：TCP 目标仍为 `Offline`；端口/配对方式待确认。
- 其他 HarmonyOS 7 机型、折叠屏/平板、横屏坐标。
- 安全界面黑屏行为、长时间（数小时）稳定性。
- 60fps 模式对 DevEco 版本、Java、HOScrcpy 6.8 `.so` 的依赖较强；换机/升级后可能启动失败，需按日志修复，不再有截图降级。

如果换机型或系统升级后某条命令失效，只需调整 `DeckModel.captureFrame` / `press` / `sendText` 中的命令字符串；`diagnose.sh` 会先告诉你哪条不可用。

---

## 12. 参考资料

- 华为 HarmonyOS 7 开发者 Beta 公告：<https://www.huawei.com/cn/news/2026/6/harmonyos7-hdc>
- HarmonyOS UI 测试框架（UiTest）使用指导：<https://developer.huawei.com/consumer/cn/doc/doccenter-testing/uitest-guidelines>
- `snapshot_display` 等 OpenHarmony 截屏方式：<https://cloud.tencent.cn/developer/article/2518376>
- HOScrcpy（OpenHarmony 投屏工具）：<https://atomgit.com/OpenHarmonyToolkitsPlaza/HOScrcpy>
- hnscrcpy 协议与真机标定笔记：<https://github.com/taxiao213/hnscrcpy>
- OpenHarmony UiTest 文档（命令表）：<https://gitee.com/openharmony/docs>

---

*HarmonyDeck 与华为无隶属关系；HarmonyOS、DevEco、hdc 等名称归其权利人所有。*
