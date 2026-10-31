import AppKit
import Foundation

/// A locally rendered stand-in for a HarmonyOS phone.
/// It keeps the UI demonstrable without hardware and is also used for the
/// exported design preview.
@MainActor
final class MockPhone {
    let size = CGSize(width: 1272, height: 2860)

    enum Page: Equatable {
        case home
        case settings
        case notes
        case gallery
        case music
        case camera
        case recents
        case generic(String)
    }

    private struct MockApp {
        let name: String
        let glyph: String
        let color: NSColor
    }

    private let apps: [MockApp] = [
        MockApp(name: "图库", glyph: "相", color: NSColor(hd: 0xF472B6)),
        MockApp(name: "设置", glyph: "设", color: NSColor(hd: 0x7C8798)),
        MockApp(name: "音乐", glyph: "音", color: NSColor(hd: 0xEF4444)),
        MockApp(name: "相机", glyph: "拍", color: NSColor(hd: 0x64748B)),
        MockApp(name: "备忘录", glyph: "记", color: NSColor(hd: 0xFBBF24)),
        MockApp(name: "浏览器", glyph: "览", color: NSColor(hd: 0x38BDF8)),
        MockApp(name: "时钟", glyph: "钟", color: NSColor(hd: 0x1E293B)),
        MockApp(name: "天气", glyph: "天", color: NSColor(hd: 0x0EA5E9)),
        MockApp(name: "文件", glyph: "文", color: NSColor(hd: 0x3B82F6)),
        MockApp(name: "健康", glyph: "健", color: NSColor(hd: 0xF43F5E)),
        MockApp(name: "钱包", glyph: "钱", color: NSColor(hd: 0x111827)),
        MockApp(name: "应用市场", glyph: "市", color: NSColor(hd: 0xE11D48)),
        MockApp(name: "邮件", glyph: "邮", color: NSColor(hd: 0x2563EB)),
        MockApp(name: "计算器", glyph: "算", color: NSColor(hd: 0xF97316)),
        MockApp(name: "播客", glyph: "播", color: NSColor(hd: 0x8B5CF6)),
        MockApp(name: "指南针", glyph: "指", color: NSColor(hd: 0x475569)),
        MockApp(name: "视频", glyph: "视", color: NSColor(hd: 0x7C3AED)),
        MockApp(name: "智慧生活", glyph: "智", color: NSColor(hd: 0x0EA5E9)),
        MockApp(name: "运动健康", glyph: "运", color: NSColor(hd: 0x22C55E)),
        MockApp(name: "华为商城", glyph: "商", color: NSColor(hd: 0xEF4444)),
        MockApp(name: "阅读", glyph: "读", color: NSColor(hd: 0xF59E0B)),
        MockApp(name: "翻译", glyph: "译", color: NSColor(hd: 0x06B6D4)),
        MockApp(name: "遥控", glyph: "遥", color: NSColor(hd: 0x64748B)),
        MockApp(name: "云空间", glyph: "云", color: NSColor(hd: 0x3B82F6))
    ]

    private let dockApps: [MockApp] = [
        MockApp(name: "电话", glyph: "话", color: NSColor(hd: 0x22C55E)),
        MockApp(name: "信息", glyph: "信", color: NSColor(hd: 0x34D399)),
        MockApp(name: "浏览器", glyph: "览", color: NSColor(hd: 0x38BDF8)),
        MockApp(name: "相机", glyph: "拍", color: NSColor(hd: 0x64748B))
    ]

    var page: Page = .home
    var pageIndex = 0
    var lastTouch: CGPoint?
    var note = "今晚 21:30 产品同步\n\n• 投屏链路已打通\n• 点击延迟约 120 ms\n• 明天评审交互稿"
    var volume: CGFloat = 0.45
    var showVolume = false

    // MARK: - Public actions

    func tap(_ point: CGPoint) {
        lastTouch = point
        if page != .home {
            if point.y < 210 && point.x < 190 {
                page = .home
                pageIndex = 0
            }
            return
        }

        if let app = homeApp(at: point) {
            open(app)
            return
        }
        if let app = dockApp(at: point) {
            open(app)
        }
    }

    func swipe(from: CGPoint, to: CGPoint) {
        lastTouch = to
        let dx = to.x - from.x
        if page == .home {
            if dx < -140, pageIndex == 0 { pageIndex = 1 }
            else if dx > 140, pageIndex == 1 { pageIndex = 0 }
        } else if dx > 160 {
            page = .home
        }
    }

    func scroll(_ delta: CGFloat, at point: CGPoint) {
        lastTouch = point
        if page == .home {
            if delta < 0, pageIndex == 0 { pageIndex = 1 }
            if delta > 0, pageIndex == 1 { pageIndex = 0 }
        }
    }

    func press(_ key: DeckKey) {
        lastTouch = nil
        switch key {
        case .back, .home, .wake:
            page = .home
            pageIndex = 0
            showVolume = false
        case .recents:
            page = .recents
        case .volumeUp:
            volume = min(1, volume + 0.1)
            showVolume = true
        case .volumeDown:
            volume = max(0, volume - 0.1)
            showVolume = true
        case .power:
            page = .recents
        }
    }

    func input(_ text: String) {
        note += "\n" + text
        page = .notes
        lastTouch = nil
    }

    // MARK: - Rendering

    func render() -> NSImage {
        NSImage(size: size, flipped: true) { [weak self] rect in
            guard let self else { return false }
            self.draw(in: rect)
            return true
        }
    }

    private func draw(in rect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.saveGState()
        drawBackground(context)
        drawStatusBar(context)
        switch page {
        case .home:
            drawHome(context)
        case .settings:
            drawSettings(context)
        case .notes:
            drawNotes(context)
        case .gallery:
            drawGallery(context)
        case .music:
            drawMusic(context)
        case .camera:
            drawCamera(context)
        case .recents:
            drawRecents(context)
        case .generic(let name):
            drawGeneric(context, name: name)
        }
        if showVolume { drawVolumeHUD(context) }
        if page != .camera { drawHomeIndicator() }
        drawTouch(context)
        context.restoreGState()
    }

    private func drawBackground(_ context: CGContext) {
        let colors = [
            NSColor(hd: 0x0A111C).cgColor,
            NSColor(hd: 0x11202A).cgColor,
            NSColor(hd: 0x271525).cgColor
        ] as CFArray
        if let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: colors,
            locations: [0, 0.55, 1]
        ) {
            context.drawLinearGradient(
                gradient,
                start: CGPoint(x: 0, y: 0),
                end: CGPoint(x: size.width, y: size.height),
                options: []
            )
        }

        // Soft colour blooms.
        let blooms: [(CGRect, NSColor)] = [
            (CGRect(x: -260, y: 200, width: 900, height: 900), NSColor(hd: 0x22D3EE).withAlphaComponent(0.10)),
            (CGRect(x: 700, y: 1650, width: 900, height: 900), NSColor(hd: 0xF472B6).withAlphaComponent(0.08))
        ]
        for (frame, color) in blooms {
            context.setFillColor(color.cgColor)
            context.fillEllipse(in: frame)
        }
    }

    private func drawStatusBar(_ context: CGContext) {
        drawText("21:47", x: 92, y: 58, size: 38, weight: .semibold, color: .white)
        drawText("5G", x: 990, y: 64, size: 30, weight: .medium, color: .white.withAlphaComponent(0.9))

        // Wi-Fi arcs.
        context.setStrokeColor(NSColor.white.withAlphaComponent(0.9).cgColor)
        context.setLineWidth(5)
        context.setLineCap(.round)
        for index in 0..<3 {
            let radius = CGFloat(9 + index * 9)
            context.addArc(
                center: CGPoint(x: 1100, y: 92),
                radius: radius,
                startAngle: .pi * 1.22,
                endAngle: .pi * 1.78,
                clockwise: false
            )
            context.strokePath()
        }
        context.setFillColor(NSColor.white.cgColor)
        context.fillEllipse(in: CGRect(x: 1095, y: 88, width: 10, height: 10))

        // Battery.
        let battery = CGRect(x: 1140, y: 57, width: 62, height: 30)
        context.setStrokeColor(NSColor.white.withAlphaComponent(0.55).cgColor)
        context.setLineWidth(3)
        context.addPath(CGPath(roundedRect: battery, cornerWidth: 8, cornerHeight: 8, transform: nil))
        context.strokePath()
        context.setFillColor(NSColor.white.withAlphaComponent(0.9).cgColor)
        context.fill(CGRect(x: battery.minX + 5, y: battery.minY + 5, width: 44, height: 20))
        context.fill(CGRect(x: battery.maxX + 3, y: battery.midY - 6, width: 4, height: 12))
    }

    private func drawHome(_ context: CGContext) {
        drawText("21:47", x: 90, y: 190, width: size.width - 180, size: 178, weight: .ultraLight, color: .white, align: .center)
        drawText("10 月 31 日  星期五", x: 90, y: 420, width: size.width - 180, size: 36, weight: .medium, color: .white.withAlphaComponent(0.72), align: .center)
        drawText("18°  多云", x: 90, y: 486, width: size.width - 180, size: 32, weight: .regular, color: .white.withAlphaComponent(0.55), align: .center)

        let visible = visibleApps()
        let iconSize: CGFloat = 144
        let gapX: CGFloat = 92
        let startX = (size.width - (CGFloat(4) * iconSize + CGFloat(3) * gapX)) / 2
        let startY: CGFloat = 600
        let stepY: CGFloat = 310

        for (index, app) in visible.enumerated() {
            let column = index % 4
            let row = index / 4
            let origin = CGPoint(
                x: startX + CGFloat(column) * (iconSize + gapX),
                y: startY + CGFloat(row) * stepY
            )
            drawApp(app, at: origin, size: iconSize)
        }

        // Page dots.
        let dotY: CGFloat = 2140
        for index in 0..<2 {
            let dot = CGRect(x: size.width / 2 - 18 + CGFloat(index) * 30, y: dotY, width: 12, height: 12)
            context.setFillColor(NSColor.white.withAlphaComponent(index == pageIndex ? 0.9 : 0.28).cgColor)
            context.fillEllipse(in: dot)
        }

        // Dock.
        let dockRect = CGRect(x: 86, y: 2310, width: size.width - 172, height: 320)
        rounded(dockRect, radius: 92, fill: NSColor.white.withAlphaComponent(0.11))
        context.setStrokeColor(NSColor.white.withAlphaComponent(0.10).cgColor)
        context.setLineWidth(2)
        context.addPath(CGPath(roundedRect: dockRect, cornerWidth: 92, cornerHeight: 92, transform: nil))
        context.strokePath()

        let dockSize: CGFloat = 132
        let dockGap: CGFloat = 150
        let totalWidth = CGFloat(4) * dockSize + CGFloat(3) * dockGap
        let dockStartX = (size.width - totalWidth) / 2
        for (index, app) in dockApps.enumerated() {
            drawApp(
                app,
                at: CGPoint(x: dockStartX + CGFloat(index) * (dockSize + dockGap), y: 2404),
                size: dockSize,
                showLabel: false
            )
        }
    }

    private func drawApp(_ app: MockApp, at origin: CGPoint, size iconSize: CGFloat, showLabel: Bool = true) {
        let rect = CGRect(x: origin.x, y: origin.y, width: iconSize, height: iconSize)
        let radius = iconSize * 0.25
        rounded(rect, radius: radius, fill: app.color)

        if let context = NSGraphicsContext.current?.cgContext {
            context.saveGState()
            context.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
            context.clip()
            let gloss = [
                NSColor.white.withAlphaComponent(0.22).cgColor,
                NSColor.white.withAlphaComponent(0.0).cgColor
            ] as CFArray
            if let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: gloss,
                locations: [0, 1]
            ) {
                context.drawLinearGradient(
                    gradient,
                    start: CGPoint(x: rect.minX, y: rect.minY),
                    end: CGPoint(x: rect.maxX, y: rect.maxY),
                    options: []
                )
            }
            context.restoreGState()
        }

        drawText(
            app.glyph,
            x: rect.minX,
            y: rect.minY + iconSize * 0.20,
            width: iconSize,
            size: iconSize * 0.42,
            weight: .semibold,
            color: .white.withAlphaComponent(0.96),
            align: .center
        )

        if showLabel {
            drawText(
                app.name,
                x: rect.minX - 24,
                y: rect.maxY + 18,
                width: iconSize + 48,
                size: 28,
                weight: .regular,
                color: .white.withAlphaComponent(0.86),
                align: .center
            )
        }
    }

    private func drawSettings(_ context: CGContext) {
        drawHeader("设置")

        let items: [(String, String)] = [
            ("WLAN", "wifi"),
            ("蓝牙", "dot.radiowaves.left.and.right"),
            ("移动网络", "antenna.radiowaves.left.and.right"),
            ("显示和亮度", "sun.max"),
            ("声音和振动", "speaker.wave.2"),
            ("电池", "battery.75"),
            ("存储", "internaldrive"),
            ("关于手机", "info.circle")
        ]

        for (index, item) in items.enumerated() {
            let y = 240 + CGFloat(index) * 156
            let row = CGRect(x: 56, y: y, width: size.width - 112, height: 132)
            rounded(row, radius: 30, fill: NSColor.white.withAlphaComponent(0.055))
            rounded(CGRect(x: row.minX + 30, y: row.minY + 26, width: 80, height: 80), radius: 22, fill: NSColor(hd: 0x2B3542))
            drawText(item.0.prefix(1).description, x: row.minX + 30, y: row.minY + 42, width: 80, size: 36, weight: .semibold, color: .white, align: .center)
            drawText(item.0, x: row.minX + 140, y: row.minY + 44, size: 34, weight: .medium, color: .white.withAlphaComponent(0.92))
            drawText("›", x: row.maxX - 70, y: row.minY + 30, width: 40, size: 46, weight: .regular, color: .white.withAlphaComponent(0.35), align: .right)
        }
    }

    private func drawNotes(_ context: CGContext) {
        drawHeader("备忘录")
        drawText("今晚 21:30 产品同步", x: 76, y: 250, width: size.width - 152, size: 54, weight: .bold, color: .white)
        drawText(note, x: 76, y: 360, width: size.width - 152, size: 34, weight: .regular, color: .white.withAlphaComponent(0.72), lineSpacing: 16)
        drawText("由 HarmonyDeck 输入的文字会出现在这里", x: 76, y: 2540, width: size.width - 152, size: 24, weight: .regular, color: .white.withAlphaComponent(0.35))
    }

    private func drawGallery(_ context: CGContext) {
        drawHeader("图库")
        let colors: [NSColor] = [0x22D3EE, 0xF472B6, 0xFBBF24, 0x4ADE80, 0x60A5FA, 0xA78BFA]
            .map { NSColor(hd: UInt32($0)) }
        let tile: CGFloat = 350
        let gap: CGFloat = 26
        for index in 0..<6 {
            let column = index % 3
            let row = index / 3
            let rect = CGRect(
                x: 60 + CGFloat(column) * (tile + gap),
                y: 240 + CGFloat(row) * (tile + gap),
                width: tile,
                height: tile
            )
            let color = colors[index % colors.count]
            rounded(rect, radius: 32, fill: color.withAlphaComponent(0.75))
            if let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: [color.withAlphaComponent(0.9).cgColor, color.withAlphaComponent(0.25).cgColor] as CFArray,
                locations: [0, 1]
            ) {
                context.saveGState()
                context.addPath(CGPath(roundedRect: rect, cornerWidth: 32, cornerHeight: 32, transform: nil))
                context.clip()
                context.drawLinearGradient(gradient, start: CGPoint(x: rect.minX, y: rect.minY), end: CGPoint(x: rect.maxX, y: rect.maxY), options: [])
                context.restoreGState()
            }
        }
    }

    private func drawMusic(_ context: CGContext) {
        drawHeader("正在播放")
        let art = CGRect(x: 146, y: 320, width: 980, height: 980)
        rounded(art, radius: 64, fill: NSColor(hd: 0x1F2937))
        if let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: [NSColor(hd: 0x4ADE80).withAlphaComponent(0.85).cgColor, NSColor(hd: 0x22D3EE).withAlphaComponent(0.35).cgColor] as CFArray,
            locations: [0, 1]
        ) {
            context.saveGState()
            context.addPath(CGPath(roundedRect: art, cornerWidth: 64, cornerHeight: 64, transform: nil))
            context.clip()
            context.drawRadialGradient(gradient, startCenter: CGPoint(x: art.midX - 180, y: art.midY - 200), startRadius: 20, endCenter: CGPoint(x: art.midX, y: art.midY), endRadius: 700, options: [])
            context.restoreGState()
        }
        drawText("♪", x: art.minX, y: art.minY + 320, width: art.width, size: 300, weight: .thin, color: .white.withAlphaComponent(0.9), align: .center)
        drawText("夜航", x: 100, y: 1420, width: size.width - 200, size: 64, weight: .bold, color: .white, align: .center)
        drawText("Harmony Sessions", x: 100, y: 1510, width: size.width - 200, size: 32, weight: .regular, color: .white.withAlphaComponent(0.55), align: .center)
        drawText("⏮      ⏸      ⏭", x: 100, y: 1720, width: size.width - 200, size: 90, weight: .regular, color: .white.withAlphaComponent(0.85), align: .center)
    }

    private func drawCamera(_ context: CGContext) {
        if let context = NSGraphicsContext.current?.cgContext {
            context.setFillColor(NSColor.black.cgColor)
            context.fill(CGRect(origin: .zero, size: size))
        }
        let viewfinder = CGRect(x: 60, y: 220, width: size.width - 120, height: 1900)
        rounded(viewfinder, radius: 40, fill: NSColor(hd: 0x111827))
        if let context = NSGraphicsContext.current?.cgContext {
            context.setStrokeColor(NSColor.white.withAlphaComponent(0.18).cgColor)
            context.setLineWidth(2)
            for index in 1..<3 {
                let x = viewfinder.minX + viewfinder.width * CGFloat(index) / 3
                context.move(to: CGPoint(x: x, y: viewfinder.minY))
                context.addLine(to: CGPoint(x: x, y: viewfinder.maxY))
                let y = viewfinder.minY + viewfinder.height * CGFloat(index) / 3
                context.move(to: CGPoint(x: viewfinder.minX, y: y))
                context.addLine(to: CGPoint(x: viewfinder.maxX, y: y))
            }
            context.strokePath()
        }
        drawText("1×", x: 100, y: 1810, size: 34, weight: .semibold, color: .yellow)
        drawText("拍照", x: 100, y: 2320, width: size.width - 200, size: 30, weight: .medium, color: .white.withAlphaComponent(0.5), align: .center)
        if let context = NSGraphicsContext.current?.cgContext {
            context.setStrokeColor(NSColor.white.withAlphaComponent(0.9).cgColor)
            context.setLineWidth(8)
            context.strokeEllipse(in: CGRect(x: size.width / 2 - 90, y: 2390, width: 180, height: 180))
            context.setFillColor(NSColor.white.cgColor)
            context.fillEllipse(in: CGRect(x: size.width / 2 - 70, y: 2410, width: 140, height: 140))
        }
    }

    private func drawRecents(_ context: CGContext) {
        drawText("最近任务", x: 60, y: 100, width: size.width - 120, size: 40, weight: .semibold, color: .white, align: .center)
        let cards = ["设置", "备忘录", "图库"]
        for (index, name) in cards.enumerated() {
            let rect = CGRect(x: 70, y: 260 + CGFloat(index) * 700, width: size.width - 140, height: 620)
            rounded(rect, radius: 40, fill: NSColor.white.withAlphaComponent(0.08))
            drawText(name, x: rect.minX + 40, y: rect.minY + 36, size: 32, weight: .semibold, color: .white.withAlphaComponent(0.75))
            rounded(CGRect(x: rect.minX + 40, y: rect.minY + 110, width: rect.width - 80, height: 460), radius: 26, fill: NSColor(hd: 0x1A2430))
        }
    }

    private func drawGeneric(_ context: CGContext, name: String) {
        drawHeader(name)
        let icon = CGRect(x: size.width / 2 - 170, y: 760, width: 340, height: 340)
        rounded(icon, radius: 84, fill: NSColor(hd: 0x243040))
        drawText(String(name.prefix(1)), x: icon.minX, y: icon.minY + 76, width: icon.width, size: 150, weight: .semibold, color: .white.withAlphaComponent(0.9), align: .center)
        drawText("演示页面", x: 100, y: 1180, width: size.width - 200, size: 44, weight: .semibold, color: .white.withAlphaComponent(0.86), align: .center)
        drawText("在真机上这里会是应用的真实界面", x: 100, y: 1260, width: size.width - 200, size: 28, weight: .regular, color: .white.withAlphaComponent(0.45), align: .center)
    }

    private func drawHeader(_ title: String) {
        drawText("‹", x: 56, y: 82, size: 74, weight: .light, color: .white.withAlphaComponent(0.9))
        drawText(title, x: 160, y: 104, width: size.width - 320, size: 40, weight: .semibold, color: .white, align: .center)
    }

    private func drawHomeIndicator() {
        rounded(
            CGRect(x: (size.width - 340) / 2, y: 2790, width: 340, height: 9),
            radius: 4.5,
            fill: NSColor.white.withAlphaComponent(0.45)
        )
    }

    private func drawVolumeHUD(_ context: CGContext) {
        let rect = CGRect(x: 80, y: 180, width: size.width - 160, height: 96)
        rounded(rect, radius: 32, fill: NSColor.black.withAlphaComponent(0.55))
        drawText("音量", x: rect.minX + 36, y: rect.minY + 28, size: 30, weight: .medium, color: .white.withAlphaComponent(0.85))
        let track = CGRect(x: rect.minX + 150, y: rect.minY + 40, width: rect.width - 190, height: 16)
        rounded(track, radius: 8, fill: NSColor.white.withAlphaComponent(0.2))
        rounded(CGRect(x: track.minX, y: track.minY, width: track.width * volume, height: track.height), radius: 8, fill: NSColor.white.withAlphaComponent(0.9))
    }

    private func drawTouch(_ context: CGContext) {
        guard let point = lastTouch else { return }
        context.setStrokeColor(NSColor(hd: 0x4ADE80).withAlphaComponent(0.7).cgColor)
        context.setLineWidth(3)
        context.strokeEllipse(in: CGRect(x: point.x - 34, y: point.y - 34, width: 68, height: 68))
        context.setFillColor(NSColor(hd: 0x4ADE80).withAlphaComponent(0.16).cgColor)
        context.fillEllipse(in: CGRect(x: point.x - 12, y: point.y - 12, width: 24, height: 24))
    }

    // MARK: - Layout hit testing

    private func visibleApps() -> [MockApp] {
        pageIndex == 0 ? Array(apps.prefix(20)) : Array(apps.suffix(4))
    }

    private func homeApp(at point: CGPoint) -> MockApp? {
        let iconSize: CGFloat = 144
        let gapX: CGFloat = 92
        let startX = (size.width - (CGFloat(4) * iconSize + CGFloat(3) * gapX)) / 2
        let startY: CGFloat = 600
        let stepY: CGFloat = 310
        let visible = visibleApps()

        for (index, app) in visible.enumerated() {
            let column = index % 4
            let row = index / 4
            let rect = CGRect(
                x: startX + CGFloat(column) * (iconSize + gapX),
                y: startY + CGFloat(row) * stepY,
                width: iconSize,
                height: iconSize + 60
            ).insetBy(dx: -20, dy: -16)
            if rect.contains(point) { return app }
        }
        return nil
    }

    private func dockApp(at point: CGPoint) -> MockApp? {
        let dockSize: CGFloat = 132
        let dockGap: CGFloat = 150
        let totalWidth = CGFloat(4) * dockSize + CGFloat(3) * dockGap
        let startX = (size.width - totalWidth) / 2
        for (index, app) in dockApps.enumerated() {
            let rect = CGRect(
                x: startX + CGFloat(index) * (dockSize + dockGap),
                y: 2404,
                width: dockSize,
                height: dockSize
            ).insetBy(dx: -24, dy: -24)
            if rect.contains(point) { return app }
        }
        return nil
    }

    private func open(_ app: MockApp) {
        switch app.name {
        case "设置": page = .settings
        case "备忘录": page = .notes
        case "图库": page = .gallery
        case "音乐": page = .music
        case "相机": page = .camera
        default: page = .generic(app.name)
        }
    }

    // MARK: - Drawing helpers

    private func rounded(_ rect: CGRect, radius: CGFloat, fill: NSColor) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
        context.setFillColor(fill.cgColor)
        context.fillPath()
    }

    private func drawText(
        _ text: String,
        x: CGFloat,
        y: CGFloat,
        width: CGFloat? = nil,
        size: CGFloat,
        weight: NSFont.Weight = .regular,
        color: NSColor,
        align: NSTextAlignment = .left,
        lineSpacing: CGFloat = 6
    ) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = align
        paragraph.lineSpacing = lineSpacing
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: size, weight: weight),
            .foregroundColor: color,
            .paragraphStyle: paragraph
        ]
        let attributed = NSAttributedString(string: text, attributes: attributes)
        let maxWidth = width ?? (self.size.width - x * 2)
        let bounding = attributed.boundingRect(
            with: CGSize(width: maxWidth, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin]
        )
        attributed.draw(
            with: CGRect(x: x, y: y, width: maxWidth, height: bounding.height + lineSpacing + 4),
            options: [.usesLineFragmentOrigin]
        )
    }
}

private extension NSColor {
    convenience init(hd hex: UInt32) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255.0,
            green: CGFloat((hex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(hex & 0xFF) / 255.0,
            alpha: 1
        )
    }
}
