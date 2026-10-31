import Foundation
import CoreGraphics

enum DeviceKind: String, Hashable {
    case usb, wifi, hotspot, demo, unknown

    var label: String {
        switch self {
        case .usb: return "USB"
        case .wifi: return "Wi-Fi"
        case .hotspot: return "手机热点"
        case .demo: return "演示"
        case .unknown: return "HDC"
        }
    }

    var icon: String {
        switch self {
        case .usb: return "cable.connector"
        case .wifi: return "wifi"
        case .hotspot: return "personalhotspot"
        case .demo: return "sparkles"
        case .unknown: return "display"
        }
    }
}

struct Device: Identifiable, Hashable {
    let id: String
    var transport: String
    var state: String
    var kind: DeviceKind = .unknown

    var isConnected: Bool {
        let s = state.lowercased()
        return s.contains("connected") || s.contains("ready")
    }

    var transportLabel: String {
        kind == .unknown ? (transport.isEmpty ? "HDC" : transport.uppercased()) : kind.label
    }

    var title: String {
        kind == .demo || transport.uppercased() == "DEMO" ? "演示设备" : id
    }
}

struct LogEntry: Identifiable {
    enum Level {
        case info, success, error, command
    }

    let id = UUID()
    let date = Date()
    let level: Level
    let text: String
}

struct InfoRow: Identifiable {
    let id = UUID()
    let key: String
    let value: String
}

enum DeckKey: String {
    case back, home, recents, power, volumeUp, volumeDown, wake

    var title: String {
        switch self {
        case .back: return "返回"
        case .home: return "桌面"
        case .recents: return "多任务"
        case .power: return "电源"
        case .volumeUp: return "音量 +"
        case .volumeDown: return "音量 −"
        case .wake: return "唤醒"
        }
    }
}
