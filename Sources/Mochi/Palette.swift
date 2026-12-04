import SwiftUI

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

/// Mochi's body colors. Pink is the default, the rest are for fun.
enum MochiColor: String, CaseIterable, Identifiable {
    case pink, peach, lavender, mint

    var id: String { rawValue }
    var name: String { rawValue.capitalized }

    var light: Color {
        switch self {
        case .pink: Color(hex: 0xFFD6E7)
        case .peach: Color(hex: 0xFFE1CC)
        case .lavender: Color(hex: 0xE9DDFF)
        case .mint: Color(hex: 0xD6F7E8)
        }
    }

    var base: Color {
        switch self {
        case .pink: Color(hex: 0xFF9CC5)
        case .peach: Color(hex: 0xFFB38A)
        case .lavender: Color(hex: 0xC3A6FF)
        case .mint: Color(hex: 0x8EE3BE)
        }
    }

    var dark: Color {
        switch self {
        case .pink: Color(hex: 0xE46A9E)
        case .peach: Color(hex: 0xE5865A)
        case .lavender: Color(hex: 0x9273E0)
        case .mint: Color(hex: 0x4FB98E)
        }
    }

    var blush: Color {
        switch self {
        case .pink: Color(hex: 0xFF7EAE)
        case .peach: Color(hex: 0xFF8F70)
        case .lavender: Color(hex: 0xF59BD0)
        case .mint: Color(hex: 0xFF9CB8)
        }
    }
}

let mochiInk = Color(hex: 0x3A2633)

/// 1:05 style clock.
func formatClock(_ seconds: TimeInterval) -> String {
    let t = max(0, Int(seconds.rounded(.up)))
    return String(format: "%d:%02d", t / 60, t % 60)
}

/// 12m / 40s style, for the menu bar.
func formatShort(_ seconds: TimeInterval) -> String {
    if seconds >= 60 { return "\(Int((seconds / 60).rounded(.up)))m" }
    return "\(max(0, Int(seconds.rounded(.up))))s"
}

/// "2 min", "90 s", "1 min 30 s"
func formatDuration(_ seconds: Int) -> String {
    if seconds < 60 { return "\(seconds) s" }
    let m = seconds / 60, s = seconds % 60
    return s == 0 ? "\(m) min" : "\(m) min \(s) s"
}
