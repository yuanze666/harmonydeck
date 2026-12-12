# 安装与首次连接

> 本文是 HarmonyDeck 的完整图文安装教程。  
> 预计耗时：**20–40 分钟**，主要花在 DevEco Studio 下载和手机授权上。  
> 文中截图均来自内置演示模式，**不含真实手机画面和真实 IP**。

![安装完成后的主界面](images/main.jpg)

---

## 0. 先确认你能接受这些前置条件

HarmonyDeck 不是一个双击即用的消费级 App。它需要：

| 条件 | 说明 |
|---|---|
| Apple Silicon Mac | M1/M2/M3/M4；Intel Mac 未适配 |
| macOS 14+ | 更低版本没有完整验证 |
| DevEco Studio 26+ | 提供 `hdc`、HOScrcpy 60fps 组件和 Java |
| 手机开发者模式 | 必须手动开启 USB 调试并授权 |
| 数据线或同一局域网 | USB 最稳定；Wi-Fi/热点可用但可能掉帧 |

如果以上任何一条不满足，先不要继续；这不是可以用「替代命令」绕过的限制。

---

## 1. 安装 DevEco Studio

1. 打开华为官方下载页：[DevEco Studio](https://developer.huawei.com/consumer/cn/deveco-studio/)。
2. 下载 macOS Apple Silicon 版本。
3. 把 `DevEco-Studio.app` 拖进 `/Applications`。
4. 第一次启动 DevEco，按向导完成 SDK 初始化；至少让它下载 **OpenHarmony SDK / toolchains**。
5. 安装完成后，确认下面两个路径存在（版本号可能不同）：

```text
/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony/toolchains/hdc
/Applications/DevEco-Studio.app/Contents/plugins/screen-mirroring/lib/hosScrcpy-1.0.20-beta.jar
```

> HarmonyDeck 不内置 HOScrcpy。它从你本机的 DevEco 安装目录读取组件；组件缺失时会提示 `未找到 DevEco Studio`。
>
> 你不需要在 DevEco 里创建工程，也不需要一直打开 DevEco；但**不能删除 DevEco**，否则 H.264 组件和 hdc 会一起消失。

### 1.1 检查 Java

在终端运行：

```bash
java -version
```

如果能看到 Java 17（或更高），跳到下一步。

如果提示 `Unable to locate a Java Runtime`：

- 安装 JDK 17（Temurin / Zulu 均可）；
- 或者只使用 DevEco 自带 JBR：`/Applications/DevEco-Studio.app/Contents/jbr/Contents/Home/bin/java`。

HarmonyDeck 会优先用 `/usr/bin/java`，找不到再用 DevEco JBR。**不要求系统默认 Java 必须是 17，但 Java 必须能实际启动。**

---

## 2. 手机开启开发者模式

![手机开发者模式示意（非真机截图）](images/phone-dev-mode.png)

不同 HarmonyOS 版本的菜单名略有差异，按下面顺序找：

1. **设置 → 关于本机**
2. 连续点击「软件版本」**7 次**（以 HarmonyOS 7 为例；旧版本可能显示「版本号」）
3. 输入锁屏密码，看到「您已处于开发者模式」
4. 返回 **设置 → 系统和更新 → 开发人员选项**
5. 打开 **USB 调试**
6. 如果用无线：在同一页打开 **无线调试**，记下 IP 和端口（不要发到公开群聊）
7. USB 线连接 Mac
8. 手机弹出「允许 USB 调试吗？」→ 点 **允许**，建议勾选 **始终允许**

> 如果弹窗没有出现：换一根**支持数据传输**的线，换 USB 口，或撤销 USB 调试授权后重插。  
> 如果手机只充电不识别：把 USB 连接方式改成「传输文件/MTP」，再重新打开 USB 调试。

---

## 3. 下载并安装 HarmonyDeck

1. 打开项目的 **Releases** 页面。
2. 下载 `HarmonyDeck-0.1.0-macos-arm64.zip`。
3. 解压，把 `HarmonyDeck.app` 拖进 `/Applications`。
4. 首次打开：右键 App → **打开**。

如果 macOS 仍然拦截：

1. 打开 **系统设置 → 隐私与安全性**；
2. 在「安全性」区域点 **仍要打开**；
3. 再次确认。

> 不要从不明来源下载所谓「已签名版」。当前发布包是 ad-hoc 签名，没有 Apple 公证；只应从项目 Releases 获取。

---

## 4. 第一次启动

### 4.1 让 App 找到 hdc

App 会按顺序查找：

```text
/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony/toolchains/hdc
~/Library/Huawei/Sdk/*/openharmony/toolchains/hdc
/opt/homebrew/bin/hdc
$PATH 中的 hdc
```

如果左下角 HDC 区域显示的不是你刚安装的路径：

![点「更换」选择 hdc](images/hdc-path.png)

1. 点 HDC 右侧 **更换**；
2. 在文件选择器里按 `⌘⇧G`；
3. 粘贴 `/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony/toolchains`；
4. 选择 `hdc`，点打开；
5. 确认 HDC 路径更新。

### 4.2 选择设备

- USB 已连接时，左侧「设备」会出现你的设备；
- 点击设备行；
- 等待状态从「启动 60fps」变成 **60fps H.264 已启动**；
- 顶部显示 `60.0 fps · H.264` 左右即为正常。

![连接区：设备、无线地址、手机热点、演示模式](images/sidebar.png)

### 4.3 如果手机没出现

在终端执行（只读检查）：

```bash
/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony/toolchains/hdc list targets -v
```

预期类似：

```text
<设备序列号>    USB    Connected    localhost
```

如果显示 `Offline` / `Unauthorized`：

1. 看手机是否弹出授权框；
2. 重新插拔 USB；
3. 开发人员选项 → 撤销 USB 调试授权 → 重新插；
4. 确认 `~/.harmony` 可写；
5. 再点 App 左上角的刷新按钮。

> 不要在未确认的情况下执行 `hdc shell reboot`、删除手机文件或改动系统设置。HarmonyDeck 的文档不会要求你这样做。

---

## 5. 三种连接方式

### 5.1 USB（推荐）

- 最稳定，优先保证 60fps；
- 手机和 Mac 用数据线直连；
- 首次授权后，后续通常自动识别；
- 如果同时插着 USB 和无线，App 默认优先 USB。

### 5.2 同一 Wi-Fi

1. 手机和 Mac 连同一个 5GHz Wi-Fi；
2. 手机开发人员选项 → 无线调试；
3. 记下手机 IP 和端口（例如 `192.0.2.10:5555`，这是文档示例，不是你的地址）；
4. 在左侧「无线连接」输入 `IP:端口`；
5. 点 **连接**；
6. 如果 USB 还插着，App 可能优先 USB；需要切换时可以拔掉 USB 或显式选择 TCP 目标。

> 无线 H.264 可用，但 60fps 不保证；2.4GHz、蓝牙、省电模式都会影响。

### 5.3 手机热点

1. Mac 连接手机开启的个人热点；
2. App 左侧点 **连接手机热点**；
3. App 会自动读取手机热点的默认网关，并尝试当前无线调试端口（常见为 5555）；
4. 如果端口不是当前无线调试端口，先在「无线连接」输入实际端口再点连接。

> 热点模式适合没有共同 Wi-Fi 的场景，但延迟/帧率通常不如 USB。

---

## 6. 首次验证清单

按顺序确认：

- [ ] 手机画面出现在窗口中央，不是黑屏
- [ ] 顶部显示 `60.0 fps` 左右
- [ ] 鼠标单击能触发手机上的按钮
- [ ] 按住 1 秒能触发长按
- [ ] 拖动时画面跟随，不是松手后才动
- [ ] 双指上下滚动能滚动手机页面
- [ ] 底部「桌面 / 返回 / 多任务」可用
- [ ] 保存画面能保存当前帧
- [ ] 简约模式能进入/退出，标题栏可拖动

![主界面](images/main.jpg)

---

## 7. 卸载与重置

### 卸载 App

把 `/Applications/HarmonyDeck.app` 拖进废纸篓。

### 清理运行时缓存

HarmonyDeck 会把补丁后的 HOScrcpy jar 放在：

```text
~/Library/Application Support/HarmonyDeck/runtime/
```

需要彻底重置时可以删除该目录（不会删除手机数据）。

### 关闭手机调试

手机 → 开发人员选项 → 关闭 USB 调试。  
如果不再使用，也可以撤销 USB 调试授权。

---

## 8. 安装阶段常见问题

| 现象 | 处理 |
|---|---|
| `hdc: command not found` | DevEco 未安装或路径不对；按 4.1 手动选 hdc |
| `未找到 DevEco Studio` | 确认 `/Applications/DevEco-Studio.app` 存在；不要只安装 SDK |
| `未找到可用的 Java 运行时` | 安装 JDK 17，或确认 DevEco JBR 存在 |
| App 打不开 / 已损坏 | 右键 → 打开；系统设置 → 隐私与安全性 → 仍要打开 |
| 设备一直 Offline | 重新授权 USB 调试；换线/换口；重启本机 hdc 服务 |
| 画面黑屏 | 先点「唤醒」，再解锁手机；银行/DRM 页面本身禁止截屏 |
| 无线连不上 | 确认同一网段、端口正确、手机无线调试未关闭 |
| 60fps 起不来 | 看日志是否 `HOScrcpy`/Java 报错；按 [故障排查](TROUBLESHOOTING.md) |

更多问题见 **[TROUBLESHOOTING.md](TROUBLESHOOTING.md)**。
