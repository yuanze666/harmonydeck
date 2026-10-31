import AppKit
import SwiftUI

@main
struct HarmonyDeckApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model: DeckModel

    init() {
        if CommandLine.arguments.contains("--self-test") {
            SelfTest.run()
        }
        if let path = CommandLine.arguments.value(for: "--export-ui") {
            PreviewExport.run(path: path)
            exit(0)
        }
        let model = DeckModel()
        if CommandLine.arguments.contains("--simple") {
            model.simpleMode = true
        }
        _model = StateObject(wrappedValue: model)
    }

    var body: some Scene {
        WindowGroup("HarmonyDeck") {
            ContentView(model: model)
                .frame(
                    minWidth: model.simpleMode ? 240 : 1120,
                    minHeight: model.simpleMode ? 320 : 760
                )
                .task { model.bootstrap() }
        }
        .defaultSize(width: 1320, height: 840)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.appearance = NSAppearance(named: .darkAqua)
        NSApp.activate(ignoringOtherApps: true)

        if let path = CommandLine.arguments.value(for: "--capture-window") {
            let delay = CommandLine.arguments.value(for: "--capture-delay").flatMap(Double.init) ?? 2.0
            WindowCapture.schedule(path: path, delay: delay)
        }

        // Don't let the first TextField grab focus (and select its placeholder)
        // just because the window opened.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            for window in NSApp.windows {
                window.makeFirstResponder(nil)
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@MainActor
enum WindowCapture {
    static func schedule(path: String, delay: Double) {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            NSApp.activate(ignoringOtherApps: true)
            NSApp.windows.first?.orderFrontRegardless()
            guard let window = NSApp.windows.first(where: { $0.isVisible }),
                  let view = window.contentView,
                  let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
                FileHandle.standardError.write(Data("HarmonyDeck: no window to capture\n".utf8))
                exit(1)
            }
            view.cacheDisplay(in: view.bounds, to: rep)
            guard let png = rep.representation(using: .png, properties: [:]) else {
                FileHandle.standardError.write(Data("HarmonyDeck: png encode failed\n".utf8))
                exit(1)
            }
            do {
                try png.write(to: URL(fileURLWithPath: path))
                print("HarmonyDeck: captured window \(path)")
            } catch {
                FileHandle.standardError.write(Data("HarmonyDeck: \(error.localizedDescription)\n".utf8))
            }
            NSApp.terminate(nil)
        }
    }
}
