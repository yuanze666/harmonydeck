import SwiftUI

enum Palette {
    static let bg = Color(hex: 0x0A0C10)
    static let panel = Color(hex: 0x111419)
    static let panelRaised = Color(hex: 0x171B21)
    static let stroke = Color.white.opacity(0.075)
    static let text = Color(hex: 0xE9EDF2)
    static let dim = Color(hex: 0x8993A1)
    static let faint = Color(hex: 0x5C6675)
    static let accent = Color(hex: 0x4ADE80)
    static let accentSoft = Color(hex: 0x2FBF71)
    static let blue = Color(hex: 0x60A5FA)
    static let warn = Color(hex: 0xFBBF24)
    static let danger = Color(hex: 0xF87171)
    static let purple = Color(hex: 0xA78BFA)
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: 1
        )
    }
}

extension LinearGradient {
    static let hdAccent = LinearGradient(
        colors: [Palette.accent, Color(hex: 0x22D3EE)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}
