import AppKit
import SwiftUI

@MainActor
final class SimplePanelsController: NSObject {
    static let shared = SimplePanelsController()

    private var leftPanel: NSPanel?
    private var rightPanel: NSPanel?
    private var exitPanel: NSPanel?
    private var model: DeckModel?
    private var mainWindow: NSWindow?
    private var observers: [NSObjectProtocol] = []
    private var temporarilyHidden = false

    private let buttonWidth: CGFloat = 40
    private let sideGap: CGFloat = 24
    private let panelHeight: CGFloat = 148
    private let exitSize = NSSize(width: 92, height: 30)

    private override init() { super.init() }

    func show(model: DeckModel, mainWindow: NSWindow) {
        self.model = model
        self.mainWindow = mainWindow
        if leftPanel != nil {
            if !shouldStayHidden {
                temporarilyHidden = false
                showFloatingPanels()
                updateFrames()
            }
            return
        }

        leftPanel = makePanel(keys: [.back, .home, .recents], model: model)
        rightPanel = makePanel(keys: [.volumeUp, .volumeDown, .power], model: model)
        exitPanel = makeExitPanel(model: model)
        showFloatingPanels()
        updateFrames()

        let center = NotificationCenter.default
        for name in [NSWindow.didMoveNotification, NSWindow.didResizeNotification] {
            observers.append(center.addObserver(forName: name, object: mainWindow, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.updateFrames() }
            })
        }
        observers.append(center.addObserver(forName: NSWindow.willMiniaturizeNotification, object: mainWindow, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.hideFloatingPanels() }
        })
        observers.append(center.addObserver(forName: NSWindow.didDeminiaturizeNotification, object: mainWindow, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.scheduleRestore() }
        })
        observers.append(center.addObserver(forName: NSApplication.willHideNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.hideFloatingPanels() }
        })
        observers.append(center.addObserver(forName: NSApplication.didUnhideNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.scheduleRestore() }
        })
        observers.append(center.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.scheduleRestore() }
        })
    }

    @objc func minimizeMainWindow() {
        hideFloatingPanels()
        mainWindow?.miniaturize(nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            self?.hideFloatingPanels()
        }
    }

    func hide() {
        observers.forEach(NotificationCenter.default.removeObserver)
        observers.removeAll()
        for panel in [leftPanel, rightPanel, exitPanel].compactMap({ $0 }) {
            mainWindow?.removeChildWindow(panel)
            panel.orderOut(nil)
            panel.close()
        }
        leftPanel = nil
        rightPanel = nil
        exitPanel = nil
        model = nil
        mainWindow = nil
        temporarilyHidden = false
    }

    private var shouldStayHidden: Bool {
        guard let mainWindow else { return true }
        return temporarilyHidden || mainWindow.isMiniaturized || NSApp.isHidden
    }

    private func showFloatingPanels() {
        guard !shouldStayHidden else { return }
        for panel in [leftPanel, rightPanel, exitPanel].compactMap({ $0 }) {
            if panel.parent == nil, let mainWindow {
                mainWindow.addChildWindow(panel, ordered: .above)
            }
            panel.orderFrontRegardless()
        }
    }

    private func hideFloatingPanels() {
        temporarilyHidden = true
        for panel in [leftPanel, rightPanel, exitPanel].compactMap({ $0 }) {
            mainWindow?.removeChildWindow(panel)
            panel.orderOut(nil)
        }
    }

    private func scheduleRestore() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            guard let self, let mainWindow = self.mainWindow else { return }
            guard !mainWindow.isMiniaturized, !NSApp.isHidden else { return }
            self.temporarilyHidden = false
            self.showFloatingPanels()
            self.updateFrames()
        }
    }


    private func makePanel(keys: [DeckKey], model: DeckModel) -> NSPanel {
        let panel = makeBasePanel(size: NSSize(width: buttonWidth, height: panelHeight))
        let hosting = NSHostingView(
            rootView: SideKeys(model: model, keys: keys)
                .frame(width: buttonWidth, height: panelHeight)
        )
        hosting.frame = NSRect(x: 0, y: 0, width: buttonWidth, height: panelHeight)
        panel.contentView = hosting
        return panel
    }

    private func makeExitPanel(model: DeckModel) -> NSPanel {
        let panel = makeBasePanel(size: exitSize)
        let hosting = NSHostingView(
            rootView: SimpleExitButton(model: model)
                .frame(width: exitSize.width, height: exitSize.height)
        )
        hosting.frame = NSRect(x: 0, y: 0, width: exitSize.width, height: exitSize.height)
        panel.contentView = hosting
        return panel
    }

    private func makeBasePanel(size: NSSize) -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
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
        panel.hidesOnDeactivate = false
        return panel
    }

    private func updateFrames() {
        guard let mainWindow, let leftPanel, let rightPanel, let exitPanel else { return }
        guard !shouldStayHidden else { return }
        let frame = mainWindow.frame
        let y = frame.minY + (frame.height - panelHeight) / 2
        var leftX = frame.minX - sideGap - buttonWidth
        var rightX = frame.maxX + sideGap
        var exitX = frame.maxX + sideGap

        if let visible = mainWindow.screen?.visibleFrame {
            leftX = max(visible.minX, leftX)
            rightX = min(visible.maxX - buttonWidth, rightX)
            exitX = min(visible.maxX - exitSize.width, exitX)
        }

        leftPanel.setFrame(NSRect(x: leftX, y: y, width: buttonWidth, height: panelHeight), display: true)
        rightPanel.setFrame(NSRect(x: rightX, y: y, width: buttonWidth, height: panelHeight), display: true)
        exitPanel.setFrame(
            NSRect(x: exitX, y: frame.maxY - exitSize.height - 4, width: exitSize.width, height: exitSize.height),
            display: true
        )
    }
}

struct SimpleExitButton: View {
    @ObservedObject var model: DeckModel

    var body: some View {
        Button {
            model.simpleMode = false
        } label: {
            Label("退出简约", systemImage: "arrow.up.left.and.arrow.down.right")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Palette.dim)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(
                    Capsule()
                        .fill(Palette.panel.opacity(0.92))
                        .overlay(Capsule().stroke(Palette.stroke, lineWidth: 1))
                )
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help("退出简约模式（⌘⇧M / Esc）")
    }
}
