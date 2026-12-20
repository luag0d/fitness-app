import SwiftUI

/// The four pages in the order of the tab bar: Übersicht, Tag, Nacht, Analyse. The app
/// starts on the overview.
enum AppTab: CaseIterable {
    case overview
    case day
    case night
    case analysis

    var title: String {
        switch self {
        case .overview: "Übersicht"
        case .day: "Tag"
        case .night: "Nacht"
        case .analysis: "Analyse"
        }
    }

    var symbol: String {
        switch self {
        case .overview: "square.grid.2x2"
        case .day: "sun.max"
        case .night: "moon.fill"
        case .analysis: "chart.xyaxis.line"
        }
    }

    /// Colours of the page; the tab bar takes them too.
    var palette: Palette {
        switch self {
        case .overview: .overview
        case .day: .day
        case .night: .night
        case .analysis: .analysis
        }
    }

    /// Colour behind the status bar: the top edge of the cover, on Analyse the ground.
    var statusBackground: Color {
        switch self {
        case .overview: CoverArt.overview.top
        case .day: CoverArt.day.top
        case .night: CoverArt.night.top
        case .analysis: Palette.analysis.background
        }
    }
}

/// The metrics of Analyse in the order of the list; one of them is shown large.
enum Metric: CaseIterable, Hashable {
    case hrv
    case resting
    case sleep
    case strain
    case breathing

    var title: String {
        switch self {
        case .hrv: "HRV"
        case .resting: "Ruhepuls"
        case .sleep: "Schlafdauer"
        case .strain: "Belastung"
        case .breathing: "Atmung im Schlaf"
        }
    }

    var topic: Topic {
        switch self {
        case .hrv: .hrv
        case .resting: .pulse
        case .sleep: .sleep
        case .strain: .strain
        case .breathing: .breathing
        }
    }
}

/// Sections of Tag that other pages jump to.
enum DayAnchor: Hashable {
    case pulse
    case movement
}

/// Sheets that open from the header or from a value.
enum AppSheet: String, Identifiable {
    case band
    case profile
    case recovery
    case strain

    var id: String { rawValue }
}

/// Jumps between pages and sheets, handed to every page and detail sheet. RootView fills it;
/// all closures run on the main actor. `open`, `openDay` and `select` close an open sheet.
struct Navigator {
    var open: @MainActor (AppTab) -> Void
    /// Switches to Tag and scrolls to the section.
    var openDay: @MainActor (DayAnchor) -> Void
    /// Switches to Analyse with this metric.
    var select: @MainActor (Metric) -> Void
    var show: @MainActor (AppSheet) -> Void
}
