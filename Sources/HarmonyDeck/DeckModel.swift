import AppKit
import Foundation
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class DeckModel: ObservableObject {
    // Connection
    @Published var hdcPath: String
    @Published var hdcVersion = ""
    @Published var hdcMissing = false
    @Published var devices: [Device] = []
    @Published var selectedDeviceID: String?
    @Published var isMock = false
    @Published var isPreview = false
    @Published var isBusy = false
    @Published var statusText = "未连接"
    @Published var wirelessAddress = UserDefaults.standard.string(forKey: "wirelessAddress") ?? ""

    // Screen
    @Published var frame: NSImage?
    @Published var pixelSize: CGSize = .zero
    @Published var deviceScreenSize: CGSize = .zero
    @Published var h264Active = false
    @Published var h264Starting = false
    let h264 = H264StreamController()
    private var h264RestartAttempts = 0
    @Published var isStreaming = false
    @Published var fps: Double = 0
    @Published var latencyMS: Int = 0
    @Published var stageMessage: String?
    @Published var errorText: String?
    @Published var lastTouch: CGPoint?
    private var scrollTouchActive = false
    private var scrollTouchPoint: CGPoint = .zero
    private var scrollAccumulator: CGFloat = 0
    private var scrollEndTask: Task<Void, Never>?

    // Input / info
    @Published var textDraft = ""
    @Published var infoRows: [InfoRow] = []
    @Published var infoLoading = false
    @Published var showInfo = false
    @Published var logs: [LogEntry] = []

    let mock = MockPhone()

    private var client: HDCClient?
    private var pollTask: Task<Void, Never>?
    private var actionChain: Task<Void, Never>?
    private var bootstrapped = false
    private let preferredDeviceID = CommandLine.arguments.value(for: "--device")
    private var refreshing = false
    private var recoveryInFlight = false
    private var lastRecoveryAttempt = Date.distantPast
    private var activityToken: NSObjectProtocol?
    private var activationObserver: NSObjectProtocol?
    // MARK: - Lifecycle

    init(preview: Bool = false) {
        try? "".write(to: URL(fileURLWithPath: "/tmp/harmonydeck.log"), atomically: false, encoding: .utf8)
        isPreview = preview
        let argumentPath = CommandLine.arguments.value(for: "--hdc")
        let savedPath = UserDefaults.standard.string(forKey: "hdcPath")
        hdcPath = argumentPath ?? savedPath ?? ""

        h264.onFPS = { [weak self] value in
            guard let self, self.h264Active else { return }
            self.fps = min(value, 60.0)
        }
        h264.onInputLatency = { [weak self] ms in
            self?.log(.command, "触摸回执 · \(ms) ms")
        }
        h264.onFrame = { [weak self] image, native in
            guard let self, self.h264Active else { return }
            self.frame = image
            if native.width > 0 { self.pixelSize = native }
        }
        activationObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.restartIfFrameStale() }
        }

        h264.onExit = { [weak self] log in
            guard let self, self.h264Active else { return }
            self.h264Active = false
            self.h264Starting = false
            self.isStreaming = false
            self.fps = 0
            self.endActivity()
            self.log(.error, "60fps 流退出：\(log.suffix(4000))")

            // Retry once on a transient helper exit; never fall back to
            // screenshot streaming.
            if self.h264RestartAttempts < 1 {
                self.h264RestartAttempts += 1
                self.errorText = "60fps 流断开，正在自动重连…"
                Task {
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                    await MainActor.run { self.startH264() }
                }
            } else {
                self.errorText = "60fps 流已断开，请点「继续 60fps」重试"
                self.stageMessage = "60fps 已断开"
            }
        }
        h264.onError = { [weak self] message in
            self?.log(.error, "60fps：\(message)")
        }
        NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.h264.stop() }
        }

        if preview {
            isMock = true
            selectedDeviceID = "DEMO"
            devices = [Device(id: "DEMO", transport: "DEMO", state: "Connected", kind: .demo)]
            frame = mock.render()
            pixelSize = mock.size
            statusText = "本地渲染 · 已就绪"
            if let url = HDCClient.discover(preferred: hdcPath) {
                hdcPath = url.path
            }
            populateMockInfo()
            logs = [
                LogEntry(level: .success, text: "演示设备已就绪"),
                LogEntry(level: .info, text: "点击图标、拖动翻页试试"),
                LogEntry(level: .command, text: "轻触 512, 1480 · 96 ms"),
                LogEntry(level: .command, text: "滑动 900,1900 → 900,900 · 188 ms"),
                LogEntry(level: .success, text: "已写入备忘录：明天评审交互稿"),
                LogEntry(level: .command, text: "按键 · 返回 · 112 ms"),
                LogEntry(level: .info, text: "滚轮 → 上下滑动已启用"),
                LogEntry(level: .success, text: "演示会话持续运行中")
            ]
            return
        }

        if let url = HDCClient.discover(preferred: hdcPath) {
            client = HDCClient(executable: url)
            hdcPath = url.path
        } else {
            hdcMissing = true
            statusText = "未找到 hdc"
        }

        if CommandLine.arguments.contains("--mock") {
            enterMock()
        }
    }

    func bootstrap() {
        guard !bootstrapped, !isPreview else { return }
        bootstrapped = true

        guard let client else {
            log(.error, "未找到 hdc，请安装 DevEco Studio 或手动选择")
            return
        }

        Task {
            if let version = try? await client.version() {
                self.hdcVersion = version
                self.log(.info, "hdc \(version)")
            }
            await self.refreshDevices()
        }

        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                guard let self else { return }
                if self.isPreview || self.isMock { continue }
                await self.refreshDevices()
            }
        }
    }

    var selectedDevice: Device? {
        devices.first { $0.id == selectedDeviceID }
    }

    var isLive: Bool {
        isStreaming || isMock
    }

    var selectedDisplayName: String {
        if isMock { return "演示设备" }
        if let model = infoRows.first(where: { $0.key == "型号" })?.value, !model.isEmpty {
            return model
        }
        return selectedDeviceID ?? "未选择设备"
    }

    // MARK: - Devices

    func refreshDevices() async {
        guard !isMock, !isPreview, !refreshing else { return }
        guard let client else {
            hdcMissing = true
            return
        }

        refreshing = true
        defer { refreshing = false }

        do {
            var found = try await client.listTargets()
            let gateway = await HDCClient.defaultGateway()
            if let gateway {
                for index in found.indices where found[index].kind == .wifi && found[index].id.hasPrefix("\(gateway):") {
                    found[index].kind = .hotspot
                }
            }
            hdcMissing = false
            devices = found

            if let selected = selectedDeviceID {
                if let current = found.first(where: { $0.id == selected }) {
                    statusText = current.isConnected
                        ? "\(current.id) · \(current.transportLabel)"
                        : "\(current.id) · \(current.state)"
                    if !current.isConnected {
                        stopH264()
                        frame = nil
                        pixelSize = .zero
                        // A USB unplug/replug can leave the old target in an
                        // Unknown state while another transport (usually TCP)
                        // is still usable. Move to it instead of going idle.
                        if let fallback = found.first(where: { $0.isConnected && $0.id != current.id }) {
                            log(.info, "\(current.id) 已断开，切换到 \(fallback.id)")
                            selectDevice(fallback)
                        }
                    }
                } else {
                    selectedDeviceID = nil
                    frame = nil
                    pixelSize = .zero
                    statusText = "设备已断开"
                    log(.info, "设备已断开")
                    if let fallback = found.first(where: { $0.isConnected }) {
                        log(.info, "自动切换到可用设备 \(fallback.id)")
                        selectDevice(fallback)
                    }
                }
            }

            if selectedDeviceID == nil {
                let preferred = found.first(where: { $0.isConnected && $0.id == preferredDeviceID })
                let hotspot = gateway.flatMap { gw in
                    found.first(where: { $0.isConnected && $0.id.hasPrefix("\(gw):") })
                }
                let device = preferred
                    ?? hotspot
                    ?? found.first(where: { $0.isConnected && !$0.id.contains(":") })
                    ?? found.first(where: { $0.isConnected })

                if let device {
                    if hotspot?.id == device.id && preferred == nil {
                        log(.info, "检测到手机热点，优先使用 \(device.id)")
                    }
                    selectDevice(device)
                } else {
                    statusText = found.isEmpty ? "未发现设备" : "设备离线"
                }
            }

            if !found.contains(where: { $0.isConnected }) {
                scheduleWirelessRecovery(from: found)
            }
        } catch {
            if devices.isEmpty {
                statusText = "无法读取设备列表"
            }
            log(.error, "获取设备列表失败：\(error.localizedDescription)")
        }
    }

    /// When the only known wireless target is Offline, recycle the local hdc
    /// server and re-run `tconn`. This is local state only; it does not write
    /// to the phone. The 6 s throttle prevents a reconnect storm while the
    /// phone is genuinely unreachable.
    private func scheduleWirelessRecovery(from found: [Device]) {
        guard !isPreview, !isMock, !recoveryInFlight else { return }
        guard Date().timeIntervalSince(lastRecoveryAttempt) > 6 else { return }

        let target = found.first(where: { $0.kind == .hotspot })
            ?? found.first(where: { $0.kind == .wifi })
        let stored = wirelessAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        let address = target?.id ?? (Self.port(from: stored) != nil ? stored : nil)
        guard let address, Self.port(from: address) != nil else { return }

        recoveryInFlight = true
        lastRecoveryAttempt = Date()
        log(.info, "无线目标离线，自动重连 \(address)")

        Task { [weak self] in
            guard let self, let client = self.client else { return }
            await client.disconnect(address)
            await client.restartServer()
            _ = try? await client.connect(address)
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            await self.refreshDevices()
            self.recoveryInFlight = false

            if let target = self.devices.first(where: { $0.id == address && $0.isConnected }) {
                self.selectDevice(target)
                self.log(.success, "无线连接已恢复 · \(address)")
            } else {
                self.log(.error, "自动重连未成功：\(address)，请检查手机无线调试")
            }
        }
    }

    func selectDevice(_ device: Device) {
        guard !isMock, !isPreview else { return }
        guard device.isConnected else {
            errorText = "设备 \(device.id) 当前状态为 \(device.state)，请先在手机上允许调试。"
            return
        }
        if selectedDeviceID == device.id, isStreaming { return }

        if selectedDeviceID != device.id {
            stopH264()
        }
        if selectedDeviceID != device.id {
            frame = nil
            pixelSize = .zero
            lastTouch = nil
            infoRows = []
        }
        selectedDeviceID = device.id
        errorText = nil
        stageMessage = "正在连接设备…"
        Task { await connect(to: device) }
    }

    private func connect(to device: Device) async {
        guard let client else { return }
        isBusy = true
        statusText = "\(device.id) · 正在连接"
        defer { isBusy = false }

        do {
            _ = try await client.shell(device: device.id, "echo harmonydeck-ok", timeout: 8)
            hdcMissing = false
            guard selectedDeviceID == device.id else { return }
            statusText = "\(device.id) · \(device.transportLabel)"
            log(.success, "已连接 \(device.id)")
        } catch {
            guard selectedDeviceID == device.id else { return }
            stageMessage = "连接失败"
            errorText = error.localizedDescription
            statusText = "连接失败"
            log(.error, "连接失败：\(error.localizedDescription)")
            return
        }

        await loadDeviceInfo(for: device.id)
        startH264()
    }

    func connectWireless() {
        let address = wirelessAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !address.isEmpty else {
            errorText = "请输入手机的 IP:端口，例如 192.0.2.10:5555"
            return
        }
        guard let client else {
            errorText = "没有可用的 hdc"
            return
        }

        Task {
            isBusy = true
            defer { isBusy = false }
            do {
                let output = try await client.connect(address)
                if !output.isEmpty {
                    log(.info, "hdc 返回：\(output)")
                }
                try? await Task.sleep(nanoseconds: 800_000_000)
                await refreshDevices()

                if let target = devices.first(where: { $0.id == address && $0.isConnected }) {
                    UserDefaults.standard.set(address, forKey: "wirelessAddress")
                    selectDevice(target)
                    log(.success, "无线连接已就绪 · \(address)")
                    return
                }

                // hdc often answers "Target is connected, repeat operation"
                // while `list targets` still shows Unknown/Offline. Remove the
                // local target and reconnect so the real phone state is shown.
                let state = devices.first(where: { $0.id == address })?.state ?? "未出现"
                log(.info, "无线目标状态：\(state)，移除旧目标并重启本机 hdc 后重试")
                stopH264()
                await client.disconnect(address)
                await client.restartServer()
                _ = try? await client.connect(address)
                try? await Task.sleep(nanoseconds: 1_200_000_000)
                await refreshDevices()

                if let target = devices.first(where: { $0.id == address && $0.isConnected }) {
                    UserDefaults.standard.set(address, forKey: "wirelessAddress")
                    selectDevice(target)
                    log(.success, "无线连接已就绪 · \(address)")
                    return
                }
                if let fallback = devices.first(where: { $0.isConnected }) {
                    selectDevice(fallback)
                    log(.success, "无线目标未就绪，已切换到可用设备 · \(fallback.id)")
                    return
                }

                errorText = "无线目标 \(state)。已重启本机 hdc 仍不可用；请在手机「无线调试」页关闭再打开，并输入新的 IP:端口。"
                log(.error, "无线连接失败：目标状态 \(state)")
            } catch {
                errorText = error.localizedDescription
                log(.error, "无线连接失败：\(error.localizedDescription)")
            }
        }
    }

    /// The Mac has to join the phone's hotspot in macOS first. Once joined,
    /// the phone is the default gateway; reuse the port the user already has
    /// in the wireless field and connect to that gateway.
    func connectHotspot() {
        guard !isPreview, !isMock else { return }
        Task {
            guard let gateway = await HDCClient.defaultGateway() else {
                errorText = "没有检测到默认网关。请先在 macOS Wi-Fi 中连接手机热点。"
                log(.error, "热点连接：未检测到默认网关")
                return
            }

            let knownPort = devices
                .filter { $0.id.hasPrefix("\(gateway):") }
                .compactMap { Self.port(from: $0.id) }
                .first
            guard let port = Self.port(from: wirelessAddress) ?? knownPort else {
                wirelessAddress = "\(gateway):"
                errorText = "已检测到手机热点网关 \(gateway)。请在手机「无线调试」页查看端口，填成 \(gateway):端口 后点连接。"
                log(.info, "热点网关 \(gateway)；等待输入无线调试端口")
                return
            }

            wirelessAddress = "\(gateway):\(port)"
            log(.info, "检测到热点网关 \(gateway)，端口 \(port)")
            connectWireless()
        }
    }

    private static func port(from address: String) -> Int? {
        guard let last = address.split(separator: ":").last,
              let port = Int(last),
              port > 0, port < 65_536 else { return nil }
        return port
    }

    func applyHDCPath(_ url: URL) {
        Task {
            do {
                let candidate = HDCClient(executable: url)
                let version = try await candidate.version()
                self.client = candidate
                self.hdcPath = url.path
                self.hdcVersion = version
                self.hdcMissing = false
                UserDefaults.standard.set(url.path, forKey: "hdcPath")
                self.log(.success, "hdc 已就绪：\(version)")
                self.errorText = nil
                await self.refreshDevices()
            } catch {
                self.errorText = "该文件不是可用的 hdc：\(error.localizedDescription)"
                self.log(.error, "切换 hdc 失败：\(error.localizedDescription)")
            }
        }
    }

    func chooseHDC() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.message = "选择 hdc 可执行文件（通常在 DevEco Studio 的 SDK 目录内）"
        panel.prompt = "使用"
        panel.begin { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            Task { @MainActor in self?.applyHDCPath(url) }
        }
    }

    // MARK: - Streaming

    func startH264() {
        guard !isMock, !isPreview, !h264Starting, let client else { return }
        guard let device = selectedDevice else {
            if let fallback = devices.first(where: { $0.isConnected }) {
                log(.info, "没有选中设备，自动使用 \(fallback.id)")
                selectDevice(fallback)
            } else {
                errorText = "没有可用设备。请检查 USB 或无线连接。"
                log(.error, "60fps 未启动：没有可用设备")
            }
            return
        }
        guard device.isConnected else {
            if let fallback = devices.first(where: { $0.isConnected && $0.id != device.id }) {
                log(.info, "\(device.id) 已断开，自动切换到 \(fallback.id)")
                selectDevice(fallback)
            } else {
                errorText = "设备 \(device.id) 当前不可用，请重新连接。"
                log(.error, "60fps 未启动：\(device.id) 不可用")
            }
            return
        }
        h264.stop()
        h264Active = false
        h264Starting = true
        errorText = nil
        stageMessage = "正在启动 60fps H.264…"
        statusText = "\(device.id) · 启动 60fps"

        Task {
            do {
                if deviceScreenSize == .zero,
                   let output = try? await client.shell(device: device.id, "SP_daemon -screen", timeout: 8),
                   let size = Self.parseScreenSize(output) {
                    deviceScreenSize = size
                }
                // A phone hotspot is usually slower and more variable than USB.
                // Keep USB at the proven 40 Mbps, but use a lighter stream over
                // TCP so 60 fps does not collapse into latency spikes.
                let bitRate = device.transport.uppercased() == "TCP" ? 20_000_000 : 40_000_000
                log(.info, "H.264 码率 \(bitRate / 1_000_000) Mbps · \(device.transportLabel)")
                try await h264.start(hdcPath: client.executable.path, serial: device.id, bitRate: bitRate)
                guard selectedDeviceID == device.id else {
                    h264.stop()
                    h264Starting = false
                    return
                }
                h264Active = true
                h264Starting = false
                isStreaming = true
                stageMessage = nil
                if deviceScreenSize.width > 0 { pixelSize = deviceScreenSize }
                h264.nativeSize = pixelSize
                statusText = "\(device.id) · 60fps H.264"
                beginActivity()
                log(.success, "60fps H.264 已启动")
                if ProcessInfo.processInfo.environment["HARMONYDECK_DUMP"] != nil {
                    Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
                        guard let self, let image = self.h264.player.displayedImage(),
                              let tiff = image.tiffRepresentation,
                              let bitmap = NSBitmapImageRep(data: tiff),
                              let png = bitmap.representation(using: .png, properties: [:]) else { return }
                        try? png.write(to: URL(fileURLWithPath: "/tmp/hd-dump.png"))
                    }
                }
                Task {
                    try? await Task.sleep(nanoseconds: 10_000_000_000)
                    if self.h264Active { self.h264RestartAttempts = 0 }
                }

                if let raw = CommandLine.arguments.value(for: "--debug-tap") {
                    let parts = raw.split(separator: ",")
                    if parts.count == 2,
                       let x = Double(parts[0]), let y = Double(parts[1]) {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
                            self?.tap(CGPoint(x: x, y: y))
                        }
                    }
                }

                if let raw = CommandLine.arguments.value(for: "--debug-swipe") {
                    let parts = raw.split(separator: ",")
                    if parts.count == 4,
                       let x1 = Double(parts[0]), let y1 = Double(parts[1]),
                       let x2 = Double(parts[2]), let y2 = Double(parts[3]) {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
                            self?.swipe(from: CGPoint(x: x1, y: y1),
                                        to: CGPoint(x: x2, y: y2),
                                        durationMS: 500)
                        }
                    }
                }

                if let raw = CommandLine.arguments.value(for: "--debug-flick") {
                    let parts = raw.split(separator: ",")
                    if parts.count == 4,
                       let x1 = Double(parts[0]), let y1 = Double(parts[1]),
                       let x2 = Double(parts[2]), let y2 = Double(parts[3]) {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
                            self?.swipe(from: CGPoint(x: x1, y: y1),
                                        to: CGPoint(x: x2, y: y2),
                                        durationMS: 90)
                        }
                    }
                }

                // Prime the encoder: HOScrcpy only emits frames when the
                // screen changes, and volume keys produce a harmless overlay.
                Task {
                    _ = try? await client.shell(device: device.id, "uinput -K -d 16 -u 16", timeout: 5)
                    try? await Task.sleep(nanoseconds: 250_000_000)
                    _ = try? await client.shell(device: device.id, "uinput -K -d 17 -u 17", timeout: 5)
                }

                if CommandLine.arguments.contains("--h264-debug") {
                    Task {
                        try? await Task.sleep(nanoseconds: 4_000_000_000)
                        if let image = h264.player.displayedImage(),
                           let tiff = image.tiffRepresentation,
                           let bitmap = NSBitmapImageRep(data: tiff),
                           let png = bitmap.representation(using: .png, properties: [:]) {
                            try? png.write(to: URL(fileURLWithPath: "/tmp/h264-frame.png"))
                            log(.info, "H.264 调试帧已写入 /tmp/h264-frame.png")
                        } else {
                            log(.error, "H.264 未取到已显示帧")
                        }
                    }
                }
            } catch {
                h264Starting = false
                h264Active = false
                h264.stop()
                errorText = error.localizedDescription
                stageMessage = "60fps 启动失败"
                statusText = "\(device.id) · 60fps 启动失败"
                log(.error, "60fps 启动失败：\(error.localizedDescription)")
            }
        }
    }

    /// Recreate the capture/encode/transport pipeline. HOScrcpy can keep
    /// showing the last lock-screen frame after an unlock; its extension
    /// needs a fresh start to resume live frames.
    func restartH264() {
        guard !isMock, !isPreview, !h264Starting else { return }
        guard selectedDevice?.isConnected == true else { return }
        log(.info, "重新初始化 H.264 画面")
        h264RestartAttempts = 0
        stopH264()
        frame = nil
        Task {
            try? await Task.sleep(nanoseconds: 350_000_000)
            startH264()
        }
    }

    private func restartIfFrameStale() {
        guard h264Active, !h264Starting else { return }
        guard h264.lastFrameAt != .distantPast else { return }
        guard Date().timeIntervalSince(h264.lastFrameAt) > 4 else { return }
        log(.info, "画面停在旧帧，自动重连 H.264")
        restartH264()
    }

    func stopH264() {
        guard h264Active || h264Starting else { return }
        h264Active = false
        h264Starting = false
        h264.stop()
        isStreaming = false
        fps = 0
        endActivity()
        statusText = selectedDeviceID.map { "\($0) · 已暂停" } ?? "未连接"
    }

    static func parseScreenSize(_ text: String) -> CGSize? {
        let numbers = text
            .components(separatedBy: CharacterSet.decimalDigits.inverted)
            .compactMap(Int.init)
        guard numbers.count >= 2, numbers[0] > 0, numbers[1] > 0 else { return nil }
        return CGSize(width: numbers[0], height: numbers[1])
    }

    func toggleStreaming() {
        guard !isMock else { return }
        if h264Active || h264Starting {
            stopH264()
            statusText = selectedDeviceID.map { "\($0) · 已暂停" } ?? "未连接"
            log(.info, "已暂停 60fps")
            return
        }
        if selectedDeviceID == nil, let device = devices.first(where: { $0.isConnected }) {
            selectDevice(device)
        } else {
            startH264()
        }
    }

    private func beginActivity() {
        guard activityToken == nil else { return }
        activityToken = ProcessInfo.processInfo.beginActivity(
            options: [.idleDisplaySleepDisabled, .idleSystemSleepDisabled, .userInitiated],
            reason: "HarmonyDeck 正在投屏与控制设备"
        )
    }

    private func endActivity() {
        guard let token = activityToken else { return }
        ProcessInfo.processInfo.endActivity(token)
        activityToken = nil
    }

    // MARK: - Input

    func tap(_ point: CGPoint) {
        lastTouch = point
        if isMock {
            mock.tap(point)
            refreshMockFrame()
            log(.command, "轻触 \(Int(point.x)), \(Int(point.y))")
            return
        }
        guard selectedDeviceID != nil else { return }
        guard h264Active else {
            log(.info, "60fps 尚未就绪，暂不发送触摸")
            return
        }
        // Use the same uitest agent as swipe/long-press. The uinput tap
        // path can stop reaching the phone even while agent gestures work;
        // sending down/up here keeps click and drag on one reliable path.
        h264.tap(point)
        log(.command, "轻触 · \(Int(point.x)), \(Int(point.y)) · agent")
    }

    func doubleTap(_ point: CGPoint) {
        lastTouch = point
        if isMock {
            mock.tap(point)
            refreshMockFrame()
            return
        }
        guard selectedDeviceID != nil else { return }
        guard h264Active else { return }
        h264.doubleTap(point)
        log(.command, "双击 · \(Int(point.x)), \(Int(point.y)) · 低延迟")
    }

    func touchDown(_ point: CGPoint) {
        guard h264Active else { return }
        lastTouch = point
        h264.touchDown(point)
    }

    func touchMove(_ point: CGPoint) {
        guard h264Active else { return }
        lastTouch = point
        h264.touchMove(point)
    }

    func touchUp(_ point: CGPoint) {
        guard h264Active else { return }
        lastTouch = point
        h264.touchUp(point)
    }

    func flick(from start: CGPoint, at point: CGPoint, velocity: CGVector) {
        guard h264Active else { return }
        lastTouch = point
        h264.flick(at: point, velocity: velocity)
        log(.command, "甩动 · \(Int(velocity.dx)), \(Int(velocity.dy)) px/s")
    }

    func homeSwipe(from start: CGPoint) {
        guard h264Active, pixelSize.height > 0 else { return }
        let target = CGPoint(
            x: start.x,
            y: max(0, start.y - pixelSize.height * 0.12)
        )
        legacySwipe(from: start, to: target, durationMS: 80)
        log(.command, "底部上滑 · 回到桌面")
    }

    func longPress(_ point: CGPoint) {
        lastTouch = point
        if isMock {
            mock.tap(point)
            refreshMockFrame()
            log(.command, "长按 \(Int(point.x)), \(Int(point.y))")
            return
        }
        guard selectedDeviceID != nil else { return }
        guard h264Active else { return }
        h264.longPress(point)
        log(.command, "长按 · \(Int(point.x)), \(Int(point.y))")
    }

    func swipe(from start: CGPoint, to end: CGPoint, durationMS: Int) {
        lastTouch = end
        if isMock {
            mock.swipe(from: start, to: end)
            refreshMockFrame()
            log(.command, "滑动 \(Int(start.x)),\(Int(start.y)) → \(Int(end.x)),\(Int(end.y))")
            return
        }
        guard selectedDeviceID != nil else { return }
        guard h264Active, pixelSize.height > 0 else { return }
        if start.y >= pixelSize.height * 0.94, end.y < start.y {
            homeSwipe(from: start)
            return
        }
        let duration = max(80, min(1200, durationMS))
        legacySwipe(from: start, to: end, durationMS: duration)
    }

    private func legacySwipe(from start: CGPoint, to end: CGPoint, durationMS: Int) {
        let duration = max(80, min(1200, durationMS))
        guard h264Active else { return }
        // A complete down/move/up gesture, not just a move. The previous
        // "uinput -T -m" call only moved the touch point and the phone
        // correctly ignored it; the agent path sends the whole gesture.
        h264.swipe(from: start, to: end, durationMS: duration)
        log(.command, "滑动 · \(Int(start.x)),\(Int(start.y)) → \(Int(end.x)),\(Int(end.y)) · \(duration)ms · 经典")
    }

    func scroll(_ delta: CGFloat, at point: CGPoint) {
        if isMock {
            mock.scroll(delta, at: point)
            refreshMockFrame()
            return
        }
        guard selectedDeviceID != nil, pixelSize.height > 0, h264Active else { return }
        let step = max(-380, min(380, delta * 2.0))
        if abs(step) < 0.2 { return }

        // Classic scroll path: merge a burst of wheel events into one native
        // swipe, so the phone sees a real gesture rather than hundreds of
        // separate touch moves.
        scrollAccumulator += step
        scrollTouchPoint = point
        scrollEndTask?.cancel()
        scrollEndTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 90_000_000)
            guard let self, !Task.isCancelled else { return }
            let distance = max(-380, min(380, self.scrollAccumulator))
            self.scrollAccumulator = 0
            guard abs(distance) > 1 else { return }
            let start = self.scrollTouchPoint
            let end = CGPoint(
                x: start.x,
                y: min(self.pixelSize.height - 6, max(6, start.y - distance))
            )
            self.legacySwipe(from: start, to: end, durationMS: 120)
            self.log(.command, "滚轮 · 经典滑动 \(Int(distance))")
        }
    }

    func press(_ key: DeckKey) {
        if isMock {
            mock.press(key)
            refreshMockFrame()
            log(.command, "按键 · \(key.title)")
            return
        }
        guard selectedDeviceID != nil else { return }

        switch key {
        case .back:
            perform("uinput -K -d 2 -u 2", fallback: "uitest uiInput keyEvent Back", label: "返回")
        case .home:
            perform("uinput -K -d 1 -u 1", fallback: "uitest uiInput keyEvent Home", label: "桌面")
        case .recents:
            perform("uinput -K -d 2720 -u 2720", fallback: "uitest uiInput keyEvent 2720", label: "多任务")
        case .power:
            perform("uinput -K -d 18 -u 18", fallback: "uitest uiInput keyEvent Power", label: "电源")
        case .volumeUp:
            perform("uinput -K -d 16 -u 16", fallback: "uitest uiInput keyEvent 16", label: "音量 +")
        case .volumeDown:
            perform("uinput -K -d 17 -u 17", fallback: "uitest uiInput keyEvent 17", label: "音量 −")
        case .wake:
            perform("power-shell wakeup", fallback: nil, label: "唤醒")
        }
    }

    func sendText() {
        let raw = textDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return }
        let cleaned = raw
            .replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: "\n", with: " ")

        if isMock {
            mock.input(cleaned)
            refreshMockFrame()
            textDraft = ""
            log(.success, "已写入演示备忘录：\(cleaned)")
            return
        }
        guard selectedDeviceID != nil else { return }

        let escaped = cleaned.replacingOccurrences(of: "'", with: "'\\''")
        if let point = lastTouch {
            perform(
                "uitest uiInput inputText \(Int(point.x)) \(Int(point.y)) '\(escaped)'",
                fallback: "uitest uiInput text '\(escaped)'",
                label: "输入文字"
            )
        } else {
            perform(
                "uitest uiInput text '\(escaped)'",
                fallback: nil,
                label: "输入文字"
            )
        }
        textDraft = ""
    }

    private func perform(_ command: String, fallback: String?, label: String) {
        guard let client, let device = selectedDeviceID else { return }
        let previous = actionChain
        actionChain = Task { [weak self] in
            _ = await previous?.value
            guard let self else { return }
            do {
                let started = Date()
                try await client.shell(device: device, command, timeout: 12)
                let elapsed = Int(Date().timeIntervalSince(started) * 1000)
                self.log(.command, "\(label) · \(elapsed) ms")
            } catch {
                if let fallback {
                    do {
                        _ = try await client.shell(device: device, fallback, timeout: 12)
                        self.log(.success, "\(label) · 备用通道")
                        return
                    } catch {
                        // Report the primary error below.
                    }
                }
                self.log(.error, "\(label)失败：\(error.localizedDescription)")
                self.errorText = error.localizedDescription
            }
        }
    }

    // MARK: - Device info & misc

    private func loadDeviceInfo(for device: String) async {
        guard let client else { return }
        infoLoading = true
        defer { infoLoading = false }

        let probes: [(String, String)] = [
            ("型号", "param get const.product.model"),
            ("品牌", "param get const.product.brand"),
            ("系统", "param get const.ohos.fullname"),
            ("API", "param get const.ohos.apiversion"),
            ("Uitest", "uitest --version"),
            ("屏幕", "SP_daemon -screen")
        ]

        var rows: [InfoRow] = []
        for (key, command) in probes {
            guard let output = try? await client.shell(device: device, command, timeout: 8) else {
                continue
            }
            let value = cleanInfo(output)
            if key == "屏幕", let size = Self.parseScreenSize(output) {
                deviceScreenSize = size
            }
            if !value.isEmpty {
                rows.append(InfoRow(key: key, value: value))
            }
        }

        if rows.isEmpty {
            rows.append(InfoRow(key: "状态", value: "设备未返回可读信息"))
        }
        rows.append(InfoRow(key: "通道", value: "hdc · uitest / uinput"))
        infoRows = rows
    }

    private func cleanInfo(_ output: String) -> String {
        let lines = output
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        guard !lines.isEmpty else { return "" }

        if lines.count == 1, let line = lines.first, line.contains("=") {
            return line.components(separatedBy: "=").dropFirst().joined(separator: "=")
                .trimmingCharacters(in: .whitespaces)
        }
        return lines.prefix(3).joined(separator: " · ")
    }

    func saveScreenshot() {
        guard h264Active, let image = h264.player.displayedImage() else { return }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "HarmonyDeck-\(formatter.string(from: Date())).png"
        panel.canCreateDirectories = true
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }

            guard let tiff = image.tiffRepresentation,
                  let bitmap = NSBitmapImageRep(data: tiff),
                  let png = bitmap.representation(using: .png, properties: [:]) else { return }
            try? png.write(to: url)
        }
    }

    func enterMock() {
        stopH264()
        selectedDeviceID = "DEMO"
        isMock = true
        if !devices.contains(where: { $0.id == "DEMO" }) {
            devices.insert(Device(id: "DEMO", transport: "DEMO", state: "Connected", kind: .demo), at: 0)
        }
        pixelSize = mock.size
        refreshMockFrame()
        populateMockInfo()
        statusText = "本地渲染 · 已就绪"
        log(.info, "进入演示模式")
    }

    func exitMock() {
        guard isMock else { return }
        isMock = false
        selectedDeviceID = nil
        devices.removeAll { $0.id == "DEMO" }
        frame = nil
        pixelSize = .zero
        lastTouch = nil
        statusText = "未连接"
        log(.info, "退出演示模式")
        Task { await refreshDevices() }
    }

    private func refreshMockFrame() {
        frame = mock.render()
        pixelSize = mock.size
    }

    private func populateMockInfo() {
        infoRows = [
            InfoRow(key: "型号", value: "HarmonyDeck 演示设备"),
            InfoRow(key: "系统", value: "HarmonyOS 7（本地模拟）"),
            InfoRow(key: "API", value: "22"),
            InfoRow(key: "屏幕", value: "1272 × 2860 @ 60 Hz"),
            InfoRow(key: "通道", value: "Core Graphics · 本地渲染")
        ]
    }

    func log(_ level: LogEntry.Level, _ text: String) {
        logs.append(LogEntry(level: level, text: text))
        if logs.count > 160 {
            logs.removeFirst(logs.count - 160)
        }
        let line = "\(Date().formatted(date: .omitted, time: .standard)) [\(level)] \(text)\n"
        let url = URL(fileURLWithPath: "/tmp/harmonydeck.log")
        if !FileManager.default.fileExists(atPath: url.path) {
            FileManager.default.createFile(atPath: url.path, contents: nil)
        }
        if let handle = try? FileHandle(forWritingTo: url) {
            handle.seekToEndOfFile()
            try? handle.write(contentsOf: Data(line.utf8))
            try? handle.close()
        }
    }

    func clearError() {
        errorText = nil
        stageMessage = nil
    }
}

extension Array where Element == String {
    func value(for flag: String) -> String? {
        guard let index = firstIndex(of: flag), indices.contains(index + 1) else { return nil }
        return self[index + 1]
    }
}
