import SwiftUI
import UIKit

/// Colours and spacing after the layout "Höhenluft" (docs/hoehenluft.html): ink and paper,
/// ember and sky, serif titles over landscape pictures. Every colour is explicit; nothing
/// relies on the colour scheme of the system.
enum Theme {
    /// Ink: ground of Übersicht, Tag and Analyse, text on the light top of Tag.
    static let ink = Color(hex: 0x0C1C26)
    /// Paper: text on dark ground.
    static let paper = Color(hex: 0xF8F2E8)
    /// Ember ("Glut"): accent of the day pages; strain, movement and pulse.
    static let ember = Color(hex: 0xFF6B45)
    /// Sky ("Himmel"): accent of the night; recovery, HRV, sleep and breathing.
    static let sky = Color(hex: 0xA1C9FF)
    /// Grey for labels, units and notes on dark ground.
    static let muted = Color(hex: 0xA9BAC5)
    /// Hairline on dark ground: white at 14 %.
    static let rule = Color.white.opacity(0.14)
    /// Amber ("Bernstein"): notices, awake in the night, raised activation.
    static let amber = Color(hex: 0xF6CB84)
    /// Slate ("Schiefer"): movement in the activation strip.
    static let slate = Color(hex: 0x56707F)
    /// Blue: after training in the activation strip.
    static let blue = Color(hex: 0x8E91CD)
    /// Gold: symbols and tracks in the summary on Übersicht.
    static let gold = Color(hex: 0xFFB674)
    /// Captions in the summary on Übersicht and above the hero values.
    static let caption = Color(hex: 0xC3D1D8)
    /// Ground of Nacht.
    static let nightGround = Color(hex: 0x081621)

    /// Ground of the light sheets.
    static let sheetGround = Color(hex: 0xF7F3EB)
    static let sheetText = Color(hex: 0x102330)
    static let sheetMuted = Color(hex: 0x596773)
    static let sheetRule = Color(hex: 0x163343, opacity: 0x26 / 255.0)
    static let sheetAccent = Color(hex: 0xC13918)
    /// Accent inside the lists of a sheet.
    static let sheetCardAccent = Color(hex: 0x215B74)

    /// Dot of the sample notice in the header; lighter on the dark cover of Übersicht.
    static let sampleMark = Color(hex: 0xE3491C)
    static let sampleMarkOverview = Color(hex: 0xFF9862)
    /// Line between the two buttons of the header.
    static let headerDivider = Color(hex: 0x718491, opacity: 0x44 / 255.0)
    /// Switch turned on.
    static let switchOn = Color(hex: 0x1D6E5F)

    /// Side margin of every page and sheet (--gutter).
    static let gutter: CGFloat = 23
}

/// The colours of a page or sheet. Every building block reads its colours from the
/// environment (`@Environment(\.palette)`); RootView sets the palette of the page,
/// `sheetStyle()` the one of the sheets.
struct Palette: Equatable {
    var background: Color
    var text: Color
    /// Grey for labels, units, notes and axes.
    var muted: Color
    /// Hairlines between blocks and rows, grid lines, empty tracks.
    var rule: Color
    var accent: Color
    /// Accent inside the lists of a sheet; the pages use their accent.
    var cardAccent: Color
    /// Dot in front of the sample notice in the header.
    var sampleMark: Color

    static let overview = Palette(background: Theme.ink, text: Theme.paper, muted: Theme.muted, rule: Theme.rule,
                                  accent: Theme.ember, cardAccent: Theme.ember, sampleMark: Theme.sampleMarkOverview)
    static let day = Palette(background: Theme.ink, text: Theme.paper, muted: Theme.muted, rule: Theme.rule,
                             accent: Theme.ember, cardAccent: Theme.ember, sampleMark: Theme.sampleMark)
    static let night = Palette(background: Theme.nightGround, text: Theme.paper, muted: Theme.muted, rule: Theme.rule,
                               accent: Theme.sky, cardAccent: Theme.sky, sampleMark: Theme.sampleMark)
    static let analysis = Palette.day
    static let sheet = Palette(background: Theme.sheetGround, text: Theme.sheetText, muted: Theme.sheetMuted,
                               rule: Theme.sheetRule, accent: Theme.sheetAccent, cardAccent: Theme.sheetCardAccent,
                               sampleMark: Theme.sampleMark)
}

private struct PaletteKey: EnvironmentKey {
    static let defaultValue = Palette.day
}

extension EnvironmentValues {
    var palette: Palette {
        get { self[PaletteKey.self] }
        set { self[PaletteKey.self] = newValue }
    }
}

/// Each topic has one colour everywhere: symbol, chart, range. The only source of topic
/// colours; a view never picks sky or ember for a topic by itself.
enum Topic {
    case recovery
    case hrv
    case sleep
    case breathing
    case strain
    case movement
    /// Heart rate: pulse today and resting heart rate.
    case pulse
    case notice

    var color: Color {
        switch self {
        case .recovery, .hrv, .sleep, .breathing: Theme.sky
        case .strain, .movement, .pulse: Theme.ember
        case .notice: Theme.amber
        }
    }

    /// Older values in charts; the newest keeps the full colour.
    var muted: Color { color.opacity(0.54) }

    /// SF Symbol close to the icon of the layout.
    var symbol: String {
        switch self {
        case .recovery: "leaf"
        case .hrv: "waveform.path.ecg"
        case .sleep: "moon.fill"
        case .breathing: "wind"
        case .strain: "bolt.fill"
        case .movement: "figure.walk"
        case .pulse: "heart.fill"
        case .notice: "exclamationmark.circle"
        }
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

/// Type of the layout. Titles and large serif values in Iowan Old Style, everything else in
/// the system font in text styles, so Dynamic Type keeps working. Numbers have tabular digits.
extension Font {
    /// Iowan Old Style (part of iOS), scaled with Dynamic Type like the given text style.
    static func serif(_ size: CGFloat, relativeTo style: Font.TextStyle = .largeTitle) -> Font {
        .custom("IowanOldStyle-Roman", size: size, relativeTo: style)
    }

    /// Large value of a block, e.g. "72 /min" (.number).
    static var number: Font { .system(.largeTitle, weight: .medium).monospacedDigit() }
    /// Value in the hero row, the summary and blocks (.value).
    static var value: Font { .system(.title, weight: .medium).monospacedDigit() }
    /// Unit behind a value (.unit).
    static var unit: Font { .subheadline }
    /// Label and value of a list row (.item).
    static var item: Font { .subheadline.weight(.medium) }
    /// Heading inside a block (h3).
    static var heading: Font { .headline }
    /// Title of a topic with its symbol (.tag).
    static var tag: Font { .callout.weight(.semibold) }
    /// Notes and small text (.note, small, .fine).
    static var note: Font { .footnote }
    /// Legends, footer and the selection label of a chart.
    static var legend: Font { .caption }
    /// Axis labels of charts (.axis).
    static var axis: Font { .caption2 }
    /// Small uppercase line (.section, .topic), use with `eyebrow()`.
    static var eyebrow: Font { .caption2.weight(.semibold) }
}

extension View {
    /// Serif title or value with the tight tracking of the layout (-0.052 em). Sizes of the
    /// layout: 58 cover title and `.big`, 54 cover title of Übersicht, 38 band state,
    /// 32 `.summary .serif`, 30 page and sheet title (h2).
    func serif(_ size: CGFloat, relativeTo style: Font.TextStyle = .largeTitle) -> some View {
        font(.serif(size, relativeTo: style))
            .tracking(-0.052 * size)
    }

    /// Small uppercase line with wide tracking (.section, .topic).
    func eyebrow() -> some View {
        font(.eyebrow)
            .tracking(1.65)
            .textCase(.uppercase)
    }
}

/// The three pictures of the layout with the colours of their fades (.cover:before).
enum CoverArt {
    case overview
    case day
    case night

    /// File name in the app bundle, without the extension "webp".
    var resource: String {
        switch self {
        case .overview: "cover-uebersicht"
        case .day: "cover-tag"
        case .night: "cover-nacht"
        }
    }

    /// Colour above the picture and behind the status bar.
    var top: Color {
        switch self {
        case .overview: Color(hex: 0x071B25)
        case .day: Color(hex: 0xF7EFE3)
        case .night: Color(hex: 0x091521)
        }
    }

    /// Colour the picture fades into at the bottom: the ground of the page.
    var bottom: Color {
        switch self {
        case .overview, .day: Theme.ink
        case .night: Theme.nightGround
        }
    }

    /// Share of the height after which the top colour has faded out.
    var clearFrom: Double {
        switch self {
        case .overview: 0.11
        case .day, .night: 0.12
        }
    }

    /// Share of the height where the fade into the ground starts.
    var clearTo: Double {
        switch self {
        case .overview, .night: 0.77
        case .day: 0.73
        }
    }

    /// Point of the picture that stays in view when it is cropped (background-position).
    var focus: UnitPoint {
        switch self {
        case .overview: UnitPoint(x: 0.5, y: 0.5)
        case .day, .night: UnitPoint(x: 0.72, y: 1)
        }
    }

    /// Height as a share of the width (76cqw, on Übersicht 65cqw).
    var heightRatio: CGFloat {
        switch self {
        case .overview: 0.65
        case .day, .night: 0.76
        }
    }

    /// Text and symbols on the picture: ink on the light morning, paper on the dark ones.
    var text: Color {
        switch self {
        case .day: Theme.ink
        case .overview, .night: Theme.paper
        }
    }

    /// The picture, read once from the app bundle; ImageIO decodes WebP.
    @MainActor var image: UIImage? { CoverImages.image(named: resource) }
}

@MainActor
private enum CoverImages {
    private static var cache: [String: UIImage] = [:]

    static func image(named name: String) -> UIImage? {
        if let cached = cache[name] { return cached }
        guard let url = Bundle.main.url(forResource: name, withExtension: "webp"),
              let image = UIImage(contentsOfFile: url.path) else { return nil }
        cache[name] = image
        return image
    }
}
