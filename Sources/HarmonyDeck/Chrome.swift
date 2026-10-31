import AppKit
import Combine
import SwiftUI

// MARK: - Sidebar

struct Sidebar: View {
    @ObservedObject var model: DeckModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            brand

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    SideLabel("设备")
                    Spacer()
                    Button {
                        Task { await model.refreshDevices() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(Palette.dim)
                    }
                    .buttonStyle(.plain)
                    .help("刷新设备列表")
                }

                if model.hdcMissing {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 10))
                            .foregroundColor(Palette.warn)
                        Text("未找到 hdc")
                            .font(.system(size: 10.5))
                            .foregroundColor(Palette.dim)
                        Spacer()
                        Button("选择") { model.chooseHDC() }
                            .buttonStyle(.plain)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(Palette.accent)
                    }
                    .padding(9)
                    .background(RoundedRectangle(cornerRadius: 9).fill(Palette.warn.opacity(0.08)))
                    .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Palette.warn.opacity(0.18)))
                }

                if model.devices.isEmpty {
                    Text(model.isMock ? "演示设备已就绪" : "没有发现已授权的设备")
                        .font(.system(size: 10.5))
                        .foregroundColor(Palette.faint)
                        .padding(.vertical, 6)
                } else {
                    VStack(spacing: 4) {
                        ForEach(model.devices) { device in
                            DeviceRow(
                                device: device,
                                selected: model.selectedDeviceID == device.id,
                                action: { model.selectDevice(device) }
                            )
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 7) {
                SideLabel("无线连接")
                HStack(spacing: 6) {
                    if model.isPreview {
                        Text("192.0.2.10:5555")
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundColor(Palette.faint)
                            .padding(.horizontal, 9)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .frame(height: 30)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color.black.opacity(0.25)))
                            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Palette.stroke))
                    } else {
                        TextField("192.0.2.10:5555", text: $model.wirelessAddress)
                            .textFieldStyle(.plain)
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundColor(Palette.text)
                            .padding(.horizontal, 9)
                            .frame(height: 30)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color.black.opacity(0.25)))
                            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Palette.stroke))
                            .onSubmit { model.connectWireless() }
                    }

                    Button {
                        model.connectWireless()
                    } label: {
                        Text("连接")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(Palette.accent)
                            .padding(.horizontal, 9)
                            .frame(height: 30)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Palette.accent.opacity(0.13)))
                            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Palette.accent.opacity(0.22)))
                    }
                    .buttonStyle(.plain)
                }
                Text("手机需处于「无线调试」配对状态")
                    .font(.system(size: 9))
                    .foregroundColor(Palette.faint)

                Button {
                    model.connectHotspot()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "wifi.router")
                            .font(.system(size: 10, weight: .semibold))
                        Text("连接手机热点")
                            .font(.system(size: 10, weight: .semibold))
                        Spacer(minLength: 0)
                        Text("自动识别网关")
                            .font(.system(size: 9))
                            .foregroundColor(Palette.faint)
                    }
                    .foregroundColor(Palette.text)
                    .padding(.horizontal, 9)
                    .frame(maxWidth: .infinity)
                    .frame(height: 30)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.045)))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Palette.stroke))
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.system(size: 10))
                    .foregroundColor(Palette.purple)
                Text("演示模式")
                    .font(.system(size: 11))
                    .foregroundColor(Palette.text)
                Spacer()
                if model.isPreview {
                    Capsule()
                        .fill(Palette.accent)
                        .frame(width: 30, height: 17)
                        .overlay(alignment: .trailing) {
                            Circle()
                                .fill(Color(hex: 0x07120B))
                                .frame(width: 13, height: 13)
                                .padding(.trailing, 2)
                        }
                } else {
                    Toggle("", isOn: Binding(
                        get: { model.isMock },
                        set: { value in
                            if value { model.enterMock() } else { model.exitMock() }
                        }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .tint(Palette.accent)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 34)
            .background(RoundedRectangle(cornerRadius: 9).fill(Color.white.opacity(0.035)))
            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Palette.stroke))

            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    Image(systemName: "lightbulb")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(Palette.warn)
                    Text("使用提示")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundColor(Palette.dim)
                }
                TipRow("首次连接需在手机上点「允许 USB 调试」")
                TipRow("画面黑屏时，先点「唤醒」再解锁手机")
                TipRow("银行、DRM 等安全界面可能无法截屏")
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 9).fill(Color.white.opacity(0.022)))
            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Palette.stroke))

            Spacer(minLength: 4)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    SideLabel("运行日志")
                    Spacer()
                    if model.isBusy {
                        ProgressView().controlSize(.mini).scaleEffect(0.7)
                    }
                }
                if model.isPreview {
                    StaticLogPanel(entries: model.logs)
                        .frame(height: 170)
                } else {
                    LogPanel(entries: model.logs)
                        .frame(height: 170)
                }
            }

            Divider().overlay(Palette.stroke)

            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text("HDC")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(Palette.faint)
                    Spacer()
                    Button("更换") { model.chooseHDC() }
                        .buttonStyle(.plain)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(Palette.blue)
                }
                Text(model.hdcPath.isEmpty ? "未找到 hdc 可执行文件" : model.hdcPath)
                    .font(.system(size: 8.5, design: .monospaced))
                    .foregroundColor(model.hdcPath.isEmpty ? Palette.warn : Palette.faint)
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
                if !model.hdcVersion.isEmpty {
                    Text(model.hdcVersion)
                        .font(.system(size: 8.5, design: .monospaced))
                        .foregroundColor(Palette.faint.opacity(0.7))
                } else if model.isPreview {
                    Text("DevEco Studio SDK")
                        .font(.system(size: 8.5, design: .monospaced))
                        .foregroundColor(Palette.faint.opacity(0.7))
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Palette.panel)
    }

    private var brand: some View {
        HStack(spacing: 11) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(LinearGradient.hdAccent)
                Text("H")
                    .font(.system(size: 19, weight: .black, design: .rounded))
                    .foregroundColor(Color(hex: 0x08110C))
            }
            .frame(width: 38, height: 38)

            VStack(alignment: .leading, spacing: 1) {
                Text("HarmonyDeck")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundColor(Palette.text)
                Text("HarmonyOS 控制台")
                    .font(.system(size: 9.5))
                    .foregroundColor(Palette.faint)
            }
            Spacer()
        }
        .padding(.bottom, 4)
    }
}

private struct TipRow: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            Circle()
                .fill(Palette.faint)
                .frame(width: 3, height: 3)
                .padding(.top, 4)
            Text(text)
                .font(.system(size: 9.5))
                .foregroundColor(Palette.faint)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct SideLabel: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 9, weight: .bold))
            .tracking(0.8)
            .foregroundColor(Palette.faint)
    }
}

private struct DeviceRow: View {
    let device: Device
    let selected: Bool
    let action: () -> Void

    @StateObject private var hover = HoverBox()

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                ZStack {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(selected ? Palette.accent.opacity(0.14) : Color.white.opacity(0.045))
                    Image(systemName: device.kind.icon)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(selected ? Palette.accent : Palette.dim)
                }
                .frame(width: 28, height: 28)

                VStack(alignment: .leading, spacing: 1) {
                    Text(device.title)
                        .font(.system(size: 10.5, weight: .medium, design: device.transport == "DEMO" ? .default : .monospaced))
                        .foregroundColor(selected ? Palette.text : Palette.text.opacity(0.82))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(device.kind == .demo ? "本地渲染 · 已就绪" : "\(device.transportLabel) · \(device.state)")
                        .font(.system(size: 8.5))
                        .foregroundColor(device.isConnected ? Palette.faint : Palette.danger)
                        .lineLimit(1)
                }
                Spacer(minLength: 2)
                Circle()
                    .fill(device.isConnected ? Palette.accent : Palette.danger)
                    .frame(width: 6, height: 6)
                    .shadow(color: (device.isConnected ? Palette.accent : Palette.danger).opacity(0.45), radius: 2)
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundColor(Palette.accent)
                }
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(selected ? Color.white.opacity(0.055) : (hover.value ? Color.white.opacity(0.03) : .clear))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(selected ? Palette.accent.opacity(0.18) : .clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .onHover { hover.value = $0 }
    }
}

private struct StaticLogPanel: View {
    let entries: [LogEntry]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(entries.suffix(6)) { entry in
                LogRow(entry: entry)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Color.black.opacity(0.22))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(Palette.stroke, lineWidth: 1)
        )
    }
}

private struct LogPanel: View {
    let entries: [LogEntry]

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 3) {
                    if entries.isEmpty {
                        Text("等待操作…")
                            .font(.system(size: 9.5, design: .monospaced))
                            .foregroundColor(Palette.faint)
                    }
                    ForEach(entries.suffix(50)) { entry in
                        LogRow(entry: entry)
                    }
                    Color.clear.frame(height: 1).id("log-bottom")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
            }
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.black.opacity(0.22))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(Palette.stroke, lineWidth: 1)
            )
            .onChange(of: entries.count) { _, _ in
                withAnimation(.easeOut(duration: 0.15)) {
                    proxy.scrollTo("log-bottom", anchor: .bottom)
                }
            }
        }
    }
}

private struct LogRow: View {
    let entry: LogEntry

    var body: some View {
        HStack(alignment: .top, spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: 4, height: 4)
                .padding(.top, 4)
            Text(entry.text)
                .font(.system(size: 9, design: .monospaced))
                .foregroundColor(entry.level == .error ? Palette.danger.opacity(0.9) : Palette.dim)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var color: Color {
        switch entry.level {
        case .info: return Palette.blue
        case .success: return Palette.accent
        case .error: return Palette.danger
        case .command: return Palette.faint
        }
    }
}

// MARK: - Top bar

struct TopBar: View {
    @ObservedObject var model: DeckModel

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 7) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 6, height: 6)
                        .shadow(color: statusColor.opacity(0.6), radius: 4)
                    Text(deviceName)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Palette.text)
                        .lineLimit(1)
                    if model.selectedDeviceID != nil || model.isMock {
                        Text(model.statusText)
                            .font(.system(size: 10))
                            .foregroundColor(Palette.faint)
                            .lineLimit(1)
                    }
                }
                HStack(spacing: 6) {
                    Text(resolutionText)
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundColor(Palette.faint)
                    Text("·")
                        .foregroundColor(Palette.faint.opacity(0.5))
                    Text(model.isMock ? "演示模式 · 60 Hz 模拟" : "hdc · H.264")
                        .font(.system(size: 9))
                        .foregroundColor(Palette.faint)
                }
            }
            .layoutPriority(1)

            Spacer(minLength: 8)

            if model.isLive {
                HStack(spacing: 6) {
                    MetricChip(
                        text: model.isMock ? "本地演示" : String(format: "%.1f fps", model.fps),
                        tint: model.isMock ? Palette.purple : (model.fps > 0.5 ? Palette.accent : Palette.faint)
                    )
                    if model.h264Active {
                        MetricChip(text: "H.264", tint: Palette.accent)
                    } else if !model.isMock {
                        MetricChip(
                            text: "\(model.latencyMS) ms",
                            tint: model.latencyMS < 400 ? Palette.blue : Palette.warn
                        )
                    }
                }
            }

            Button {
                model.simpleMode = true
            } label: {
                Label("简约模式", systemImage: "rectangle.compress.vertical")
            }
            .buttonStyle(GhostButtonStyle())
            .help("只保留手机和侧键（⌘⇧M）")
            .keyboardShortcut("m", modifiers: [.command, .shift])

            Button {
                model.showInfo = true
            } label: {
                Label("设备信息", systemImage: "info.circle")
            }
            .buttonStyle(GhostButtonStyle())
            .disabled(!hasDevice)
            .opacity(hasDevice ? 1 : 0.35)

            Button {
                model.restartH264()
            } label: {
                Label("重连画面", systemImage: "arrow.triangle.2.circlepath")
            }
            .buttonStyle(GhostButtonStyle())
            .disabled(!canStream || model.h264Starting)
            .opacity((canStream && !model.h264Starting) ? 1 : 0.35)
            .help("手机解锁后画面停在旧帧时，重新初始化 H.264")

            Button {
                model.saveScreenshot()
            } label: {
                Label("保存画面", systemImage: "camera")
            }
            .buttonStyle(GhostButtonStyle())
            .disabled(!canCapture)
            .opacity(canCapture ? 1 : 0.35)
            .help("把当前 60fps 画面保存为 PNG")

            if model.isMock {
                HStack(spacing: 5) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 9.5, weight: .semibold))
                    Text("演示中")
                        .font(.system(size: 10.5, weight: .semibold))
                }
                .foregroundColor(Color(hex: 0x07120B))
                .padding(.horizontal, 11)
                .frame(height: 29)
                .background(Capsule().fill(Palette.accent))
            } else {
                Button {
                    model.toggleStreaming()
                } label: {
                    Label(
                        model.isStreaming ? "暂停 60fps" : "继续 60fps",
                        systemImage: model.isStreaming ? "pause.fill" : "play.fill"
                    )
                }
                .buttonStyle(GhostButtonStyle(active: model.isStreaming))
                .disabled(!canStream || model.h264Starting)
                .opacity((canStream && !model.h264Starting) ? 1 : 0.35)
            }
        }
        .padding(.horizontal, 20)
        .frame(height: 62)
        .background(Palette.panel.opacity(0.55))
        .overlay(alignment: .bottom) {
            Rectangle().fill(Palette.stroke).frame(height: 1)
        }
    }

    private var hasDevice: Bool {
        model.selectedDeviceID != nil || model.isMock
    }

    private var canCapture: Bool {
        model.h264Active
    }

    private var canStream: Bool {
        model.selectedDeviceID != nil || !model.devices.isEmpty
    }

    private var deviceName: String {
        if model.isMock { return "演示设备" }
        return model.selectedDisplayName
    }

    private var resolutionText: String {
        guard model.pixelSize.width > 0 else { return "—" }
        return "\(Int(model.pixelSize.width)) × \(Int(model.pixelSize.height))"
    }

    private var statusColor: Color {
        if model.errorText != nil { return Palette.danger }
        if model.isMock { return Palette.purple }
        if model.isStreaming { return Palette.accent }
        if model.isBusy { return Palette.warn }
        return Palette.faint
    }
}

private struct MetricChip: View {
    let text: String
    let tint: Color

    var body: some View {
        Text(text)
            .font(.system(size: 9, weight: .medium, design: .monospaced))
            .foregroundColor(tint)
            .padding(.horizontal, 7)
            .frame(height: 22)
            .background(Capsule().fill(Color.white.opacity(0.045)))
            .overlay(Capsule().strokeBorder(Palette.stroke, lineWidth: 1))
    }
}

// MARK: - Control deck

struct ControlDeck: View {
    @ObservedObject var model: DeckModel

    private struct KeySpec: Identifiable {
        let key: DeckKey
        let icon: String
        let title: String
        var id: String { key.rawValue }
    }

    private let keys: [KeySpec] = [
        KeySpec(key: .back, icon: "chevron.left", title: "返回"),
        KeySpec(key: .home, icon: "house", title: "桌面"),
        KeySpec(key: .recents, icon: "rectangle.on.rectangle", title: "多任务"),
        KeySpec(key: .volumeDown, icon: "speaker.minus", title: "音量 −"),
        KeySpec(key: .volumeUp, icon: "speaker.plus", title: "音量 +"),
        KeySpec(key: .power, icon: "power", title: "电源"),
        KeySpec(key: .wake, icon: "sun.max", title: "唤醒")
    ]

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 7) {
                ForEach(keys) { spec in
                    KeyButton(icon: spec.icon, title: spec.title, enabled: model.frame != nil || model.h264Active) {
                        model.press(spec.key)
                    }
                }

                Spacer(minLength: 8)

                Text("点击 = 轻触 · 拖动 = 滑动 · 滚轮 = 上下滑")
                    .font(.system(size: 9.5))
                    .foregroundColor(Palette.faint)
                    .lineLimit(1)
            }

            HStack(spacing: 9) {
                Image(systemName: "keyboard")
                    .font(.system(size: 12))
                    .foregroundColor(Palette.faint)

                if model.isPreview {
                    Text("先轻触手机输入框，再在这里输入文字并回车")
                        .font(.system(size: 11.5))
                        .foregroundColor(Palette.faint)
                        .padding(.horizontal, 11)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Color.black.opacity(0.22))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(Palette.stroke, lineWidth: 1)
                        )
                } else {
                    TextField("先轻触手机输入框，再在这里输入文字并回车", text: $model.textDraft)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11.5))
                        .foregroundColor(Palette.text)
                        .padding(.horizontal, 11)
                        .frame(height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Color.black.opacity(0.22))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(Palette.stroke, lineWidth: 1)
                        )
                        .onSubmit { model.sendText() }
                }

                Button {
                    model.sendText()
                } label: {
                    Image(systemName: "paperplane.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(model.textDraft.isEmpty ? Palette.faint : Palette.accent)
                        .frame(width: 32, height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(model.textDraft.isEmpty ? Color.white.opacity(0.03) : Palette.accent.opacity(0.14))
                        )
                }
                .buttonStyle(.plain)
                .disabled(model.textDraft.isEmpty)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 13)
        .background(Palette.panel.opacity(0.92))
        .overlay(alignment: .top) {
            Rectangle().fill(Palette.stroke).frame(height: 1)
        }
    }
}

private struct KeyButton: View {
    let icon: String
    let title: String
    let enabled: Bool
    let action: () -> Void

    @StateObject private var hover = HoverBox()

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .medium))
                Text(title)
                    .font(.system(size: 8.5))
            }
            .foregroundColor(enabled ? (hover.value ? Palette.text : Palette.dim) : Palette.faint.opacity(0.5))
            .frame(width: 50, height: 40)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.white.opacity(hover.value && enabled ? 0.075 : 0.035))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(Palette.stroke, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .onHover { hover.value = $0 }
        .help(title)
    }
}

// MARK: - Buttons

struct GhostButtonStyle: ButtonStyle {
    var active = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 10.5, weight: .medium))
            .foregroundColor(active ? Color(hex: 0x07120B) : Palette.text.opacity(0.9))
            .padding(.horizontal, 10)
            .frame(height: 29)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(active ? Palette.accent : Color.white.opacity(configuration.isPressed ? 0.11 : 0.055))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(active ? .clear : Palette.stroke, lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

// MARK: - Device info sheet

struct DeviceInfoSheet: View {
    @ObservedObject var model: DeckModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("设备信息")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(Palette.text)
                    Text("通过 hdc shell 读取，仅作诊断参考")
                        .font(.system(size: 10))
                        .foregroundColor(Palette.faint)
                }
                Spacer()
                if model.infoLoading {
                    ProgressView().controlSize(.small)
                }
                Button("关闭") { model.showInfo = false }
                    .buttonStyle(GhostButtonStyle())
            }

            ScrollView {
                VStack(spacing: 0) {
                    if model.infoRows.isEmpty && !model.infoLoading {
                        Text("连接设备后会自动读取型号、系统版本与 UiTest 版本。")
                            .font(.system(size: 10.5))
                            .foregroundColor(Palette.faint)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 12)
                    }
                    ForEach(model.infoRows) { row in
                        HStack(alignment: .top, spacing: 14) {
                            Text(row.key)
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundColor(Palette.faint)
                                .frame(width: 58, alignment: .leading)
                            Text(row.value)
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundColor(Palette.text.opacity(0.9))
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.vertical, 9)
                        Divider().overlay(Palette.stroke)
                    }
                }
            }
            .padding(.horizontal, 12)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.2)))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Palette.stroke))

            HStack(spacing: 10) {
                Text("指令通道：hdc → uitest / uinput")
                    .font(.system(size: 9.5, design: .monospaced))
                    .foregroundColor(Palette.faint)
                Spacer()
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(
                        model.infoRows.map { "\($0.key): \($0.value)" }.joined(separator: "\n"),
                        forType: .string
                    )
                } label: {
                    Label("复制", systemImage: "doc.on.doc")
                }
                .buttonStyle(GhostButtonStyle())
            }
        }
        .padding(20)
        .frame(width: 560, height: 440)
        .background(Palette.panel)
        .preferredColorScheme(.dark)
    }
}

private final class HoverBox: ObservableObject {
    @Published var value = false
}
