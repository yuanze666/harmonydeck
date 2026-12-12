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
        let content = Group {
            if CommandLine.arguments.contains("--simple") {
                SimplePreview(model: model)
            } else {
                ContentView(model: model)
            }
        }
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


private struct SimplePreview: View {
    @ObservedObject var model: DeckModel

    var body: some View {
        ZStack {
            Color(hex: 0x0B0F13)
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Circle().fill(Color(hex: 0xFF5F57)).frame(width: 11, height: 11)
                    Circle().fill(Color(hex: 0xFEBC2E)).frame(width: 11, height: 11)
                    Circle().fill(Color(hex: 0x28C840)).frame(width: 11, height: 11)
                    Spacer()
                    Text("HarmonyDeck")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(Palette.dim)
                    Spacer()
                    Text("退出简约")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(Palette.text)
                        .padding(.horizontal, 12)
                        .frame(height: 26)
                        .background(Capsule().fill(Color.black.opacity(0.25)))
                        .overlay(Capsule().strokeBorder(Palette.stroke))
                }
                .padding(.horizontal, 12)
                .frame(height: 38)
                .background(Color(hex: 0x2B2B30))

                HStack(spacing: 26) {
                    SideKeys(model: model, keys: [.back, .home, .recents])
                        .frame(width: 40)
                    SimplePhoneStage(model: model)
                        .frame(width: 390, height: 800)
                    SideKeys(model: model, keys: [.volumeUp, .volumeDown, .power])
                        .frame(width: 40)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.vertical, 18)
            }
        }
    }
}
