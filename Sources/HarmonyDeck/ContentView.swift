import SwiftUI

struct ContentView: View {
    @ObservedObject var model: DeckModel

    var body: some View {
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
        .background(Palette.bg)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $model.showInfo) {
            DeviceInfoSheet(model: model)
        }
    }
}
