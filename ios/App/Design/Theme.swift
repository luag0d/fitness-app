import SwiftUI

/// Colours, radii and type of the interface, taken from the layout proposal of
/// 09.12.2026 (docs/oberflaeche.md). The app always uses the dark scheme.
enum Theme {
    static let background = Color(hex: 0x0D1016)
    static let card = Color(hex: 0x161A22)
    /// Tracks, pills and fields inside a card.
    static let raised = Color(hex: 0x1F2430)
    static let tabBar = Color(hex: 0x1B202A)
    static let separator = Color(hex: 0x272D39)
    static let text = Color(hex: 0xF3F5F8)
    static let secondary = Color(hex: 0x8A93A3)
    static let disabled = Color(hex: 0x4A5262)
    /// Text on a coloured hero card.
    static let onColor = Color(hex: 0x0D1016)

    static let mint = Color(hex: 0x5FE3B0)
    static let lavender = Color(hex: 0x9D8CFF)
    static let coral = Color(hex: 0xFF8A5C)
    static let rose = Color(hex: 0xFF5F7E)
    static let sky = Color(hex: 0x5CC8FF)
    static let amber = Color(hex: 0xFFC65A)

    static let heroRadius: CGFloat = 26
    static let tileRadius: CGFloat = 22
    static let controlRadius: CGFloat = 14

    /// Space between cards and to the screen edge.
    static let spacing: CGFloat = 12
    static let screenPadding: CGFloat = 20
}

/// Each topic has one colour everywhere: dot, hero card, chart.
enum Topic {
    case recovery
    case sleep
    case strain
    case pulse
    case breathing
    case band
    case notice

    var color: Color {
        switch self {
        case .recovery: Theme.mint
        case .sleep: Theme.lavender
        case .strain: Theme.coral
        case .pulse: Theme.rose
        case .breathing, .band: Theme.sky
        case .notice: Theme.amber
        }
    }

    /// Past values in charts, the current one keeps the full colour.
    var muted: Color { color.opacity(0.5) }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

/// Rounded system font in text styles, so Dynamic Type keeps working.
extension Font {
    static var screenTitle: Font { Font.system(.largeTitle, design: .rounded, weight: .heavy) }
    static var heroValue: Font { Font.system(.title, design: .rounded, weight: .heavy) }
    static var cardValue: Font { Font.system(.title2, design: .rounded, weight: .heavy) }
    static var cardHeadline: Font { Font.system(.headline, design: .rounded, weight: .heavy) }
    static var rowLabel: Font { Font.system(.body, design: .rounded, weight: .semibold) }
    static var rowValue: Font { Font.system(.body, design: .rounded, weight: .heavy) }
    static var label: Font { Font.system(.subheadline, design: .rounded, weight: .bold) }
    static var unit: Font { Font.system(.subheadline, design: .rounded, weight: .bold) }
    static var note: Font { Font.system(.footnote, design: .rounded, weight: .semibold) }
    static var axis: Font { Font.system(.caption2, design: .rounded, weight: .bold) }
    static var button: Font { Font.system(.subheadline, design: .rounded, weight: .heavy) }
}
