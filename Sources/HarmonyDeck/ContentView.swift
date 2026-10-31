import SwiftUI

struct ContentView: View {
    @ObservedObject var model: DeckModel

    var body: some View {
        Group {
            if model.simpleMode {
                ZStack(alignment: .topTrailing) {
                    SimplePhoneStage(model: model)
                    Button {
                        model.simpleMode = false
                    } label: {
                        Label("退出简约", systemImage: "arrow.up.left.and.arrow.down.right")
                    }
                    .buttonStyle(GhostButtonStyle())
                    .keyboardShortcut("m", modifiers: [.command, .shift])
                    .keyboardShortcut(.escape, modifiers: [])
                    .padding(16)
                    .help("退出简约模式（⌘⇧M / Esc）")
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
        .background(Palette.bg)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $model.showInfo) {
            DeviceInfoSheet(model: model)
        }
    }
}
