import SwiftUI

struct ContentView: View {
    @ObservedObject var model: DeckModel

    var body: some View {
        Group {
            if model.simpleMode {
                ZStack(alignment: .topTrailing) {
                    SimplePhoneStage(model: model)
                    Button("退出简约") { model.simpleMode = false }
                        .keyboardShortcut("m", modifiers: [.command, .shift])
                        .keyboardShortcut(.escape, modifiers: [])
                        .frame(width: 0, height: 0)
                        .opacity(0)
                        .accessibilityHidden(true)
                }
            } else {
                HStack(spacing: 0) {
                    Sidebar(model: model)
                        .frame(width: 276)

                    Rectangle()
                        .fill(Palette.stroke)
                        .frame(width: 1)

                    VStack(spacing: 0) {
                        TopBar(model: model)
                        PhoneStage(model: model)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        ControlDeck(model: model)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .background(model.simpleMode ? Color.clear : Palette.bg)
        .background(WindowTransparency(model: model, transparent: model.simpleMode, aspect: model.pixelSize))
        .preferredColorScheme(.dark)
        .sheet(isPresented: $model.showInfo) {
            DeviceInfoSheet(model: model)
        }
    }
}

private struct WindowTransparency: NSViewRepresentable {
    let model: DeckModel
    let transparent: Bool
    let aspect: CGSize
    @MainActor private static var savedFrames: [ObjectIdentifier: NSRect] = [:]

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { apply(to: view.window) }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async { apply(to: nsView.window) }
    }

    private func apply(to window: NSWindow?) {
        guard let window else { return }
        window.isOpaque = !transparent
        window.backgroundColor = transparent ? .clear : .windowBackgroundColor
        window.contentView?.wantsLayer = true
        window.contentView?.layer?.backgroundColor = transparent
            ? NSColor.clear.cgColor
            : NSColor.windowBackgroundColor.cgColor
        window.titlebarAppearsTransparent = transparent
        window.titleVisibility = transparent ? .hidden : .visible
        window.hasShadow = !transparent

        for buttonType in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            window.standardWindowButton(buttonType)?.isHidden = false
        }
        let minimizeButton = window.standardWindowButton(.miniaturizeButton)
        if transparent {
            minimizeButton?.target = SimplePanelsController.shared
            minimizeButton?.action = #selector(SimplePanelsController.minimizeMainWindow)
        } else {
            minimizeButton?.target = nil
            minimizeButton?.action = nil
        }

        if transparent {
            window.contentMinSize = NSSize(width: 240, height: 320)
            let key = ObjectIdentifier(window)
            if Self.savedFrames[key] == nil {
                Self.savedFrames[key] = window.frame
            }
            let target = simpleWindowSize(for: window)
            if abs(window.frame.width - target.width) > 1
                || abs(window.frame.height - target.height) > 1 {
                var frame = window.frame
                frame.origin.x += (frame.width - target.width) / 2
                frame.origin.y += (frame.height - target.height) / 2
                frame.size = target
                if let visible = window.screen?.visibleFrame ?? NSScreen.main?.visibleFrame {
                    frame.origin.x = max(visible.minX, min(frame.origin.x, visible.maxX - target.width))
                    frame.origin.y = max(visible.minY, min(frame.origin.y, visible.maxY - target.height))
                }
                window.setFrame(frame, display: true, animate: false)
            }
            SimplePanelsController.shared.show(model: model, mainWindow: window)
        } else {
            window.contentMinSize = NSSize(width: 1120, height: 760)
            SimplePanelsController.shared.hide()
            let key = ObjectIdentifier(window)
            if var saved = Self.savedFrames.removeValue(forKey: key) {
                if let visible = window.screen?.visibleFrame ?? NSScreen.main?.visibleFrame {
                    saved.origin.x = max(visible.minX, min(saved.origin.x, visible.maxX - saved.width))
                    saved.origin.y = max(visible.minY, min(saved.origin.y, visible.maxY - saved.height))
                }
                window.setFrame(saved, display: true, animate: false)
            }
        }
    }

    private func simpleWindowSize(for window: NSWindow) -> NSSize {
        let ratio = aspect.width > 0
            ? aspect.width / aspect.height
            : 1320.0 / 2848.0
        let visible = window.screen?.visibleFrame.size ?? NSSize(width: 1440, height: 900)
        let titlebarHeight = max(24, window.frame.height - window.contentLayoutRect.height)
        let maxPhoneHeight = max(300, min(860, visible.height - titlebarHeight - 70))
        var phoneHeight = maxPhoneHeight
        var phoneWidth = phoneHeight * ratio
        let maxWindowWidth = max(260, visible.width * 0.9)
        if phoneWidth > maxWindowWidth {
            phoneWidth = max(240, maxWindowWidth)
            phoneHeight = phoneWidth / ratio
        }
        return NSSize(width: phoneWidth, height: phoneHeight + titlebarHeight)
    }
}
