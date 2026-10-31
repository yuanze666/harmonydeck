import AppKit
import SwiftUI

@MainActor
enum PreviewExport {
    static func run(path: String) {
        _ = NSApplication.shared

        let model = DeckModel(preview: true)
        if CommandLine.arguments.contains("--simple") {
            model.simpleMode = true
        }
        let content = ContentView(model: model)
            .frame(width: 1440, height: 900)
            .environment(\.colorScheme, .dark)

        let renderer = ImageRenderer(content: content)
        renderer.scale = 2
        renderer.isOpaque = true

        guard let image = renderer.nsImage,
              let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let png = bitmap.representation(using: .png, properties: [:]) else {
            FileHandle.standardError.write(Data("HarmonyDeck: UI render failed\n".utf8))
            exit(1)
        }

        do {
            try png.write(to: URL(fileURLWithPath: path))
            print("HarmonyDeck: wrote \(path)")
        } catch {
            FileHandle.standardError.write(Data("HarmonyDeck: \(error.localizedDescription)\n".utf8))
            exit(1)
        }
    }
}
