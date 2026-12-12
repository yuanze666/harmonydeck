# 故障排查

> 先看 **运行日志** 面板，再按错误关键字查本文。  
> 日志可能含设备序列号/IP，发到公开 issue 前请先脱敏。

## 快速定位

| 现象 | 先查 |
|---|---|
| 设备不出现 | `hdc list targets -v`、USB 授权、HDC 路径 |
| 一直黑屏 | 手机是否锁屏/息屏；点「唤醒」并解锁 |
| 60fps 起不来 | DevEco 是否存在、Java 是否可用、HOScrcpy 组件版本 |
| 点击/拖动慢 | 输入回执日志、是否 H.264 仍在运行 |
| 双指滚动无效 | 光标是否在手机画面内；是否处于 H.264 模式 |
| 画面卡住 | 点「重连画面」；查 Java/HOScrcpy 日志 |
| 无线掉线 | 同一网段、端口、5GHz、省电策略 |

---

## 1. `hdc: command not found` / 找不到设备

### 检查 hdc 路径

```bash
/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony/toolchains/hdc list targets -v
```

如果这个命令不存在，说明 DevEco 没装到 `/Applications`，或 SDK 没装完整。

### 在 App 里更换

![HDC 路径](images/hdc-path.png)

左下角 HDC → **更换** → 选择：

```text
/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony/toolchains/hdc
```

### 设备列表为空

1. 确认数据线支持数据传输（不是纯充电线）；
2. 手机开发人员选项 → 撤销 USB 调试授权；
3. 重新插线，手机弹窗点「允许」；
4. 确认 `~/.harmony` 可写；
5. 点 App 左上角刷新。

> 不要用未知脚本「修复」授权；也不要执行会重启手机或清数据的命令。

---

## 2. 设备显示 Offline / Unauthorized

### Unauthorized

- 手机没有点「允许」；
- 或之前点了「拒绝」；
- 开发人员选项 → 撤销 USB 调试授权 → 重新插线 → 重新允许。

### Offline

- 换 USB 口/线；
- 手机锁屏时先解锁；
- 本机 hdc 服务状态异常时，可以重启**本机** hdc 服务（不是重启手机）：

```bash
/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony/toolchains/hdc kill
/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony/toolchains/hdc list targets -v
```

如果无线目标显示 `Offline` 但网络是通的，通常是本机 hdc daemon 缓存了失效目标；App 会尝试移除旧目标并重启本机 hdc 服务。

---

## 3. 黑屏

### 3.1 手机锁屏/息屏

- 点底部「唤醒」；
- 在手机上解锁；
- 等 1 秒看画面是否恢复。

H.264 投屏在安全锁屏/密码页可能拿到黑帧，这是系统安全行为。

### 3.2 银行 / DRM / 安全页面

这些页面禁止屏幕捕获，属于系统限制，App 无法绕过。

### 3.3 解锁后仍黑

1. 看顶部是否仍显示 `60.0 fps`；
2. 点「重连画面」；
3. 检查日志是否出现 `H.264 流退出`、`UNAVAILABLE`、`HOScrcpy` 或 Java 错误；
4. 参考第 4 节。

---

## 4. 60fps H.264 启动失败

App 会显示错误并支持「重试」；没有截图降级模式。

### `未找到 DevEco Studio`

确认：

```text
/Applications/DevEco-Studio.app
/Applications/DevEco-Studio.app/Contents/plugins/screen-mirroring/lib/hosScrcpy-1.0.20-beta.jar
```

存在。不要只安装 SDK 而删除 DevEco App。

### `未找到可用的 Java 运行时`

终端运行：

```bash
java -version
```

如果不可用，安装 JDK 17，或确认：

```text
/Applications/DevEco-Studio.app/Contents/jbr/Contents/Home/bin/java
```

存在且可执行。

### HOScrcpy 6.9 报 protobuf 符号错误

日志中可能出现：

```text
Dlopen ... symbol not found: _ZN6google8protobuf8internal14UntypedMapBase14ClearTableImplEb
```

这是 HOScrcpy 6.9 的 protobuf ABI 不兼容。当前实现固定使用 **6.8** 的 `libscrcpy_server_unix_6.8.z.so`。不要自行替换成 6.9 后继续排查输入问题。

### `UNAVAILABLE: Network closed for unknown reason`

- USB：重新插拔，确认手机未休眠；
- 无线：确认手机和 Mac 在同一网段，端口未变；
- 点「重连画面」；
- 如果自动重试后进入错误状态，手动重连即可，不会退回截图模式。

### App 提示 `HosStream` / `NoClassDefFoundError`

发布包应包含：

```text
HarmonyDeck.app/Contents/Resources/java/HosStream.class
HarmonyDeck.app/Contents/Resources/java/HosStream$Agent.class
```

如果你从源码构建后只剩第一个 class，重新执行：

```bash
./scripts/build-app.sh
```

---

## 5. 鼠标点击/拖动不跟手

先看日志：

```text
TOUCH touchDown ...
触摸回执 · 15 ms
TOUCH touchUp ...
```

如果回执正常但画面动作慢，通常是**画面显示延迟**，不是触摸事件没发出去。

### 5.1 单击慢

- 确认 H.264 仍在运行（顶部 FPS 不为 0）；
- 单击是按下/抬起两个事件，手机可能在抬起时才执行动作；
- 之前的一次快速甩动如果还在惯性尾，会延迟下一次点击；新版本会在 `touchDown` 时取消旧尾。

### 5.2 拖动慢

- 不要用「松手后才发滑动」的旧版本；
- 当前版本按下即 `touchDown`，拖动实时 `touchMove`；
- 如果仍慢，检查日志里是否有大量 `TOUCH` 回执堆积，或 H.264 是否在重新启动。

### 5.3 水平滑动还在动

- 新版本左右快速滑动不追加惯性尾，松手即 `touchUp`；
- 如果仍漂移，确认你运行的是最新构建，而不是旧 `dist/HarmonyDeck.app`。

### 5.4 双指滚动无效

- 光标必须在**手机画面内**；
- 先点一下手机画面激活窗口（如果窗口未激活）；
- 滚轮/双指事件由 App 的本地事件监视器按光标位置路由；
- 如果完全无日志，检查是否被其他窗口或系统手势拦截。

---

## 6. 按键无效

- 返回/桌面/多任务/音量/电源走 `uinput -K`；
- 某些系统页面会拦截按键；
- 检查设备是否仍连接，日志是否有 `按键` 命令；
- 不要连续快速点击电源键，以免触发系统组合键。

---

## 7. 无线 / 热点

### 无线连不上

```bash
hdc list targets -v
hdc tconn <手机IP>:<端口>
```

确认：

- 手机和 Mac 在同一网段；
- 手机无线调试没有关闭；
- 端口是当前无线调试页显示的端口（每次可能变化）；
- 没有 VPN/防火墙拦截。

### 热点

- Mac 连手机热点后，App 会自动读默认网关；
- 如果网关不是手机，先断开其他网络；
- 端口不是当前无线调试端口 时，先在无线地址里输入实际端口；
- 热点通常比 USB 慢，60fps 不保证。

### 无线目标 Offline

App 会：

1. 校验 `list targets`；
2. 移除失效目标；
3. 重启本机 hdc 服务；
4. 重试连接；
5. USB 消失时自动切换另一个已连接目标。

如果仍失败，按第 2 节手动检查本机 hdc 状态。

---

## 8. 日志与反馈

日志位置：

- App 内「运行日志」；
- App 同时写入 `/tmp/harmonydeck.log`（如果开启文件日志）。

提交 issue 时请提供：

- macOS 版本、芯片；
- 手机型号、HarmonyOS 版本；
- USB / Wi-Fi / 热点；
- 错误日志（**先删除 IP、序列号、手机号、账号**）；
- 是否能稳定复现。

不要上传真实手机画面、聊天记录、相册或未脱敏日志。
