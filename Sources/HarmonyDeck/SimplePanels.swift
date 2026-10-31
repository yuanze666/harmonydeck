import AppKit
import SwiftUI

@MainActor
final class SimplePanelsController {
    static let shared = SimplePanelsController()

    private var leftPanel: NSPanel?
    private var rightPanel: NSPanel?
    private var model: DeckModel?
    private var mainWindow: NSWindow?
    private var observers: [NSObjectProtocol] = []

    private let buttonWidth: CGFloat = 40
    private let sideGap: CGFloat = 24
    private let panelHeight: CGFloat = 148

    private init() {}

    func show(model: DeckModel, mainWindow: NSWindow) {
        self.model = model
        self.mainWindow = mainWindow
        if leftPanel != nil {
            updateFrames()
            return
        }

        leftPanel = makePanel(keys: [.back, .home, .recents], model: model)
        rightPanel = makePanel(keys: [.volumeUp, .volumeDown, .power], model: model)
        leftPanel?.orderFrontRegardless()
        rightPanel?.orderFrontRegardless()
        updateFrames()

        let center = NotificationCenter.default
        for name in [NSWindow.didMoveNotification, NSWindow.didResizeNotification] {
            observers.append(center.addObserver(forName: name, object: mainWindow, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.updateFrames() }
            })
        }
    }

    func hide() {
        observers.forEach(NotificationCenter.default.removeObserver)
        observers.removeAll()
        leftPanel?.orderOut(nil)
        rightPanel?.orderOut(nil)
        leftPanel?.close()
        rightPanel?.close()
        leftPanel = nil
        rightPanel = nil
        model = nil
        mainWindow = nil
    }

    private func makePanel(keys: [DeckKey], model: DeckModel) -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: buttonWidth, height: panelHeight),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isFloatingPanel = true
        panel.becomesKeyOnlyIfNeeded = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isReleasedWhenClosed = false

        let hosting = NSHostingView(
            rootView: SideKeys(model: model, keys: keys)
                .frame(width: buttonWidth, height: panelHeight)
        )
        hosting.frame = NSRect(x: 0, y: 0, width: buttonWidth, height: panelHeight)
        panel.contentView = hosting
        return panel
    }

    private func updateFrames() {
        guard let mainWindow, let leftPanel, let rightPanel else { return }
        let frame = mainWindow.frame
        let y = frame.minY + (frame.height - panelHeight) / 2
        var leftX = frame.minX - sideGap - buttonWidth
        var rightX = frame.maxX + sideGap

        if let visible = mainWindow.screen?.visibleFrame {
            leftX = max(visible.minX, leftX)
            rightX = min(visible.maxX - buttonWidth, rightX)
        }

        leftPanel.setFrame(NSRect(x: leftX, y: y, width: buttonWidth, height: panelHeight), display: true)
        rightPanel.setFrame(NSRect(x: rightX, y: y, width: buttonWidth, height: panelHeight), display: true)
    }
}
