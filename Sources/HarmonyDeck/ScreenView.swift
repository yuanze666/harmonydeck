import AppKit
import SwiftUI

extension NSImage {
    var pixelSize: CGSize {
        if let representation = representations.first, representation.pixelsWide > 0, representation.pixelsHigh > 0 {
            return CGSize(width: representation.pixelsWide, height: representation.pixelsHigh)
        }
        return size
    }
}

enum MouseEvent {
    case tap(CGPoint)
    case longPress(CGPoint)
    case swipe(CGPoint, CGPoint, Int)
    case scroll(CGFloat, CGPoint)
    case touchDown(CGPoint)
    case touchMove(CGPoint)
    case touchUp(CGPoint)
    case flick(CGPoint, CGPoint, CGVector)
    case homeSwipe(CGPoint)
}

struct PhoneStage: View {
    @ObservedObject var model: DeckModel

    var body: some View {
        GeometryReader { geometry in
            let dims = dimensions(for: geometry.size)
            let screenWidth = dims.width
            let screenHeight = dims.height

            ZStack {
                StageBackdrop()

                if model.frame != nil || model.h264Active {
                    ZStack {
                        Ellipse()
                            .fill(Palette.accent.opacity(0.10))
                            .frame(width: screenWidth * 1.35, height: screenHeight * 0.9)
                            .blur(radius: 90)

                        phone(screenWidth: screenWidth, screenHeight: screenHeight)
                    }
                } else {
                    EmptyStage(model: model)
                }

                if let message = model.stageMessage, model.frame == nil {
                    VStack(spacing: 10) {
                        ProgressView()
                            .controlSize(.small)
                            .tint(Palette.accent)
                        Text(message)
                            .font(.system(size: 12))
                            .foregroundColor(Palette.dim)
                    }
                    .padding(18)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Palette.panelRaised.opacity(0.9)))
                    .padding(.bottom, 60)
                }

                if let error = model.errorText {
                    errorBanner(error)
                        .frame(maxWidth: 560)
                        .padding(.horizontal, 24)
                        .padding(.bottom, 22)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func dimensions(for size: CGSize) -> (width: CGFloat, height: CGFloat) {
        let ratio = model.pixelSize.width > 0
            ? model.pixelSize.width / model.pixelSize.height
            : 1272.0 / 2860.0
        var height = max(320, size.height - 44)
        var width = height * ratio
        let maxWidth = max(220, size.width - 90)
        if width > maxWidth {
            width = maxWidth
            height = width / ratio
        }
        return (width, height)
    }

    private func phone(screenWidth: CGFloat, screenHeight: CGFloat) -> some View {
        PhoneBody(
            model: model,
            screenWidth: screenWidth,
            screenHeight: screenHeight,
            bezel: 0
        )
    }

    private func errorBanner(_ error: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(Palette.warn)
                .font(.system(size: 13))
            VStack(alignment: .leading, spacing: 3) {
                Text("链路提示")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(Palette.text)
                Text(error)
                    .font(.system(size: 10))
                    .foregroundColor(Palette.dim)
                    .lineLimit(3)
            }
            Spacer(minLength: 8)
            Button("重试") {
                model.clearError()
                model.startH264()
            }
            .buttonStyle(.plain)
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(Palette.accent)

            Button {
                model.clearError()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(Palette.dim)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(Palette.panelRaised)
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .strokeBorder(Palette.warn.opacity(0.25), lineWidth: 1)
                )
        )
    }
}

private struct PhoneBody: View {
    @ObservedObject var model: DeckModel
    let screenWidth: CGFloat
    let screenHeight: CGFloat
    let bezel: CGFloat

    var body: some View {
        let screenRadius = screenWidth * 0.062

        ZStack {
            if bezel > 0 {
                let outerRadius = screenRadius + bezel
                RoundedRectangle(cornerRadius: outerRadius, style: .continuous)
                    .fill(Color(hex: 0x040506))
                    .frame(width: screenWidth + bezel * 2, height: screenHeight + bezel * 2)
                    .shadow(color: .black.opacity(0.7), radius: 32, x: 0, y: 20)
                    .overlay(
                        RoundedRectangle(cornerRadius: outerRadius, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [.white.opacity(0.34), .white.opacity(0.035)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                    )
            }

            ScreenSurface(model: model)
                .frame(width: screenWidth, height: screenHeight)
                .clipShape(RoundedRectangle(cornerRadius: screenRadius, style: .continuous))
        }
    }
}

struct SimplePhoneStage: View {
    @ObservedObject var model: DeckModel
    var sidePanelsVisible = true

    var body: some View {
        GeometryReader { geometry in
            let dims = dimensions(for: geometry.size)
            ZStack {
                Color.clear
                PhoneBody(
                    model: model,
                    screenWidth: dims.width,
                    screenHeight: dims.height,
                    bezel: 0
                )
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func dimensions(for size: CGSize) -> (width: CGFloat, height: CGFloat) {
        let ratio = model.pixelSize.width > 0
            ? model.pixelSize.width / model.pixelSize.height
            : 1272.0 / 2860.0
        var width = size.width
        var height = width / ratio
        if height > size.height {
            height = size.height
            width = height * ratio
        }
        return (width, height)
    }
}

struct SideKeys: View {
    @ObservedObject var model: DeckModel
    let keys: [DeckKey]

    var body: some View {
        VStack(spacing: 14) {
            ForEach(keys, id: \.self) { key in
                SideKeyButton(model: model, key: key)
            }
        }
        .frame(maxHeight: .infinity, alignment: .center)
    }
}

struct SideKeyButton: View {
    @ObservedObject var model: DeckModel
    let key: DeckKey

    var body: some View {
        Button {
            model.press(key)
        } label: {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(color)
                .frame(width: 40, height: 40)
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Color.black.opacity(0.55))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(
                            key == .power ? Palette.danger.opacity(0.35) : Palette.stroke,
                            lineWidth: 1
                        )
                )
                .shadow(color: .black.opacity(0.45), radius: 10, x: 0, y: 6)
        }
        .buttonStyle(.plain)
        .disabled(model.frame == nil && !model.h264Active)
        .opacity((model.frame == nil && !model.h264Active) ? 0.35 : 1)
        .help(key.title)
    }

    private var icon: String {
        switch key {
        case .back: return "chevron.left"
        case .home: return "house"
        case .recents: return "rectangle.on.rectangle"
        case .power: return "power"
        case .volumeUp: return "speaker.plus"
        case .volumeDown: return "speaker.minus"
        case .wake: return "sun.max"
        }
    }

    private var color: Color {
        key == .power ? Palette.danger : Palette.dim
    }
}

private struct EmptyStage: View {
    @ObservedObject var model: DeckModel

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.04))
                    .frame(width: 96, height: 96)
                Circle()
                    .strokeBorder(Palette.stroke, lineWidth: 1)
                    .frame(width: 96, height: 96)
                Image(systemName: "iphone.gen3")
                    .font(.system(size: 40, weight: .light))
                    .foregroundColor(Palette.dim)
            }

            VStack(spacing: 6) {
                Text("连接你的 HarmonyOS 设备")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(Palette.text)
                Text("手机开启「开发者模式」与「USB 调试」，用数据线连接 Mac 并在手机上允许调试。")
                    .font(.system(size: 11.5))
                    .foregroundColor(Palette.dim)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 380)
            }

            HStack(spacing: 10) {
                Button {
                    Task { await model.refreshDevices() }
                } label: {
                    Label("重新扫描", systemImage: "arrow.clockwise")
                        .font(.system(size: 12, weight: .medium))
                        .padding(.horizontal, 14)
                        .frame(height: 32)
                        .background(RoundedRectangle(cornerRadius: 9).fill(Color.white.opacity(0.07)))
                        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Palette.stroke))
                }
                .buttonStyle(.plain)
                .foregroundColor(Palette.text)

                Button {
                    model.enterMock()
                } label: {
                    Label("进入演示模式", systemImage: "sparkles")
                        .font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 14)
                        .frame(height: 32)
                        .background(RoundedRectangle(cornerRadius: 9).fill(Palette.accent.opacity(0.16)))
                        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Palette.accent.opacity(0.35)))
                }
                .buttonStyle(.plain)
                .foregroundColor(Palette.accent)
            }

            if model.hdcMissing {
                Button {
                    model.chooseHDC()
                } label: {
                    Text("未找到 hdc · 点击选择")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(Palette.warn)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(30)
    }
}

private struct ScreenSurface: View {
    @ObservedObject var model: DeckModel

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Color.black

                if model.h264Active {
                    H264VideoView(playerLayer: model.h264.player.displayLayer)
                        .frame(width: geometry.size.width, height: geometry.size.height)
                } else if let image = model.frame {
                    Image(nsImage: image)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fill)
                }

                if !model.isPreview {
                    MouseCapture(liveTouch: model.h264Active) { event in
                        handle(event, in: geometry.size)
                    }
                }

            }
            .clipped()
        }
    }

    private func handle(_ event: MouseEvent, in size: CGSize) {
        switch event {
        case .tap(let point):
            model.tap(map(point, in: size))
        case .longPress(let point):
            model.longPress(map(point, in: size))
        case .swipe(let start, let end, let duration):
            model.swipe(from: map(start, in: size), to: map(end, in: size), durationMS: duration)
        case .scroll(let delta, let point):
            model.scroll(delta, at: map(point, in: size))
        case .touchDown(let point):
            model.touchDown(map(point, in: size))
        case .touchMove(let point):
            model.touchMove(map(point, in: size))
        case .touchUp(let point):
            model.touchUp(map(point, in: size))
        case .flick(let start, let point, let velocity):
            let nativeStart = map(start, in: size)
            let native = map(point, in: size)
            let scaleX = model.pixelSize.width / max(size.width, 1)
            let scaleY = model.pixelSize.height / max(size.height, 1)
            model.flick(from: nativeStart, at: native,
                        velocity: CGVector(dx: velocity.dx * scaleX,
                                           dy: velocity.dy * scaleY))
        case .homeSwipe(let start):
            model.homeSwipe(from: map(start, in: size))
        }
    }

    private func map(_ point: CGPoint, in size: CGSize) -> CGPoint {
        guard model.pixelSize.width > 0, model.pixelSize.height > 0 else { return .zero }
        let x = point.x / max(size.width, 1) * model.pixelSize.width
        let y = point.y / max(size.height, 1) * model.pixelSize.height
        return CGPoint(
            x: min(max(x, 0), model.pixelSize.width - 1),
            y: min(max(y, 0), model.pixelSize.height - 1)
        )
    }
}

private final class CaptureNSView: NSView {
    var handler: ((MouseEvent) -> Void)?
    var liveTouch = false

    private var pressStart: CGPoint?
    private var pressTime: Date?
    private var hasDragged = false
    private var touchActive = false
    private var bottomGesture = false
    private var homeSent = false
    private var holdTimer: Timer?
    private var lastMoveSent = Date.distantPast
    private var scrollAccumulator: CGFloat = 0
    private var scrollPoint: CGPoint = .zero
    private var scrollTimer: Timer?
    private var scrollMonitor: Any?

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        // Trackpad three-finger drag starts with a left-button down. If the
        // window is inactive and we refuse first mouse, that drag is spent
        // only activating the window. Accept it so the first drag works too.
        true
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeKey()
        window?.makeFirstResponder(self)
        let point = location(of: event)
        pressStart = point
        pressTime = Date()
        hasDragged = false
        homeSent = false

        // HarmonyOS maps a long bottom-edge swipe to Recents. Keep the Home
        // edge gesture, but fire it as soon as the pointer visibly moves up;
        // it is a deliberate exception to the classic release-time gesture.
        bottomGesture = point.y >= bounds.height * 0.94
        if liveTouch, !bottomGesture {
            touchActive = true
            lastMoveSent = .distantPast
            handler?(.touchDown(point))
        }
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start = pressStart else { return }
        let point = location(of: event)
        if bottomGesture {
            if !homeSent, start.y - point.y > 18 {
                homeSent = true
                handler?(.homeSwipe(start))
            }
            return
        }
        let distance = hypot(point.x - start.x, point.y - start.y)
        if distance > 2 {
            hasDragged = true
        }
        guard liveTouch, touchActive else { return }
        let now = Date()
        guard now.timeIntervalSince(lastMoveSent) >= 0.016 else { return }
        lastMoveSent = now
        handler?(.touchMove(point))
    }

    override func mouseUp(with event: NSEvent) {
        guard let start = pressStart, let time = pressTime else { return }
        if bottomGesture {
            bottomGesture = false
            homeSent = false
            pressStart = nil
            pressTime = nil
            return
        }
        let point = location(of: event)
        let duration = Date().timeIntervalSince(time)
        let distance = hypot(point.x - start.x, point.y - start.y)

        if liveTouch, touchActive {
            touchActive = false
            if hasDragged || distance >= 8 {
                // The finger is already down and moving on the phone. Add a
                // short decaying tail for a fast flick; a slow drag simply
                // releases at the final point.
                let elapsed = max(duration, 0.06)
                let velocity = CGVector(dx: (point.x - start.x) / elapsed,
                                        dy: (point.y - start.y) / elapsed)
                let speed = hypot(velocity.dx, velocity.dy)
                let horizontal = abs(velocity.dx) > abs(velocity.dy) * 1.1
                if speed > 550, !horizontal {
                    handler?(.flick(start, point, velocity))
                } else {
                    handler?(.touchMove(point))
                    handler?(.touchUp(point))
                }
            } else {
                // Down/up at the same point is a native tap. Long press is
                // also handled by the phone's own recognizer.
                handler?(.touchUp(point))
            }
            pressStart = nil
            pressTime = nil
            hasDragged = false
            return
        }

        // Classic control path: one complete gesture is sent on release.
        // This is the same input behaviour as the first 60 fps build: tap,
        // long-press, or a single swipe, with the phone's own gesture
        // recognizer producing the fling.
        if distance < 8 {
            if duration >= 0.55 {
                handler?(.longPress(start))
            } else {
                handler?(.tap(start))
            }
        } else {
            handler?(.swipe(start, point, Int(duration * 1000)))
        }

        pressStart = nil
        pressTime = nil
        hasDragged = false
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let monitor = scrollMonitor {
            NSEvent.removeMonitor(monitor)
            scrollMonitor = nil
        }
        guard window != nil else { return }
        // Scroll events can be taken by the layer-backed video view instead of
        // this overlay. Route them by cursor position so two-finger scroll
        // always reaches the phone area.
        scrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            guard let self, let window = self.window, event.window === window else {
                return event
            }
            let point = self.convert(event.locationInWindow, from: nil)
            guard self.bounds.contains(point) else { return event }
            if !window.isKeyWindow {
                window.makeKey()
            }
            self.emitScroll(event)
            return nil
        }
    }

    deinit {
        if let monitor = scrollMonitor {
            NSEvent.removeMonitor(monitor)
        }
    }

    private func emitScroll(_ event: NSEvent) {
        let delta = -event.scrollingDeltaY
        guard abs(delta) > 0.1 else { return }
        handler?(.scroll(delta, location(of: event)))
    }

    override func scrollWheel(with event: NSEvent) {
        emitScroll(event)
    }

    private func location(of event: NSEvent) -> CGPoint {
        let point = convert(event.locationInWindow, from: nil)
        return CGPoint(
            x: min(max(point.x, 0), bounds.width),
            y: min(max(point.y, 0), bounds.height)
        )
    }
}

private struct MouseCapture: NSViewRepresentable {
    let liveTouch: Bool
    let handler: (MouseEvent) -> Void

    func makeNSView(context: Context) -> CaptureNSView {
        let view = CaptureNSView()
        view.handler = handler
        view.liveTouch = liveTouch
        return view
    }

    func updateNSView(_ nsView: CaptureNSView, context: Context) {
        nsView.handler = handler
        nsView.liveTouch = liveTouch
    }
}

private struct StageBackdrop: View {
    var body: some View {
        ZStack {
            Palette.bg

            RadialGradient(
                colors: [Palette.accent.opacity(0.055), .clear],
                center: .center,
                startRadius: 20,
                endRadius: 520
            )

            Canvas { context, size in
                var path = Path()
                let step: CGFloat = 26
                for x in stride(from: step, to: size.width, by: step) {
                    for y in stride(from: step, to: size.height, by: step) {
                        path.addEllipse(in: CGRect(x: x, y: y, width: 1.4, height: 1.4))
                    }
                }
                context.fill(path, with: .color(.white.opacity(0.045)))
            }
        }
        .ignoresSafeArea()
    }
}
