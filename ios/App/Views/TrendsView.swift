import BandKit
import SwiftUI

/// Analyse: one metric large over 7, 28 or 90 days, the latest values of all metrics below.
/// Sample values until the evaluation exists; the sleep goal comes from the profile.
struct TrendsView: View {
    let model: AppModel
    let profile: Profile
    /// The metric shown large; other pages set it via `Navigator.select`.
    @Binding var selected: Metric
    let navigator: Navigator

    @State private var days = 7
    @State private var modes = ChartModes()
    @Environment(\.palette) private var palette

    /// Scroll target at the top of the page.
    private static let top = "top"

    var body: some View {
        let now = Date()
        let start = Calendar.current.date(byAdding: .day, value: -(days - 1), to: now) ?? now
        let period = "\(start.formatted(.dateTime.day().month(.abbreviated))) – \(now.formatted(.dateTime.day().month(.abbreviated)))"
        ScrollViewReader { proxy in
            PageScroll {
                PageHeader(date: period, sample: "Beispielwerte", model: model, navigator: navigator)
                    .id(Self.top)
                SegmentedTabs(options: [(7, "7 Tage"), (28, "28 Tage"), (90, "90 Tage")], selection: $days,
                              label: "Zeitraum")
                focus(now: now)
                SectionTitle("Letzte Werte")
                    .padding(.top, 7)
                ForEach(Metric.allCases, id: \.self) { metric in
                    let points = series(metric, now: now)
                    MetricRow(title: metric.title, values: points.map(\.value),
                              value: Self.latest(points, digits: Self.digits(metric)), unit: Self.unit(metric),
                              selected: metric == selected) {
                        selected = metric
                        withAnimation {
                            proxy.scrollTo(Self.top, anchor: .top)
                        }
                    }
                }
                PageFooter()
            }
        }
    }

    /// The selected metric large: title with line or bars, value, chart and note.
    private func focus(now: Date) -> some View {
        let points = series(selected, now: now)
        let digits = Self.digits(selected)
        let averaged = selected == .sleep || selected == .strain
        let mode = modeBinding
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text(selected.title)
                    .serif(30, relativeTo: .title)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                ChartModeToggle(mode: mode)
            }
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                ValueText(value: averaged ? Self.mean(points, digits: digits) : Self.latest(points, digits: digits),
                          unit: Self.unit(selected), font: .number)
                Text(averaged ? "im Schnitt" : "letzte Nacht")
                    .font(.note)
                    .foregroundStyle(palette.muted)
            }
            TrendChart(points: points, topic: selected.topic, mode: mode.wrappedValue,
                       unit: Self.unit(selected) ?? "", digits: digits,
                       normalRange: selected == .hrv ? SampleData.hrvRange : nil,
                       goal: selected == .sleep ? profile.sleepGoalHours : nil,
                       height: 150,
                       accessibilityText: "\(selected.title) über \(days) Tage, Beispielwerte")
                // A new metric or period starts without a selected value.
                .id("\(selected)-\(days)")
                .padding(.top, 9)
            Note(note(points))
        }
        .padding(.top, 4)
    }

    /// Line or bars of the selected metric; each metric keeps its own.
    private var modeBinding: Binding<ChartMode> {
        switch selected {
        case .hrv: $modes.hrv
        case .resting: $modes.resting
        case .sleep: $modes.sleep
        case .strain: $modes.strain
        case .breathing: $modes.breathing
        }
    }

    private func series(_ metric: Metric, now: Date) -> [TrendPoint] {
        switch metric {
        case .hrv: SampleData.hrvSeries(days: days, now: now)
        case .resting: SampleData.restingSeries(days: days, now: now)
        case .sleep: SampleData.sleepHoursSeries(days: days, now: now)
        case .strain: SampleData.strainSeries(days: days, now: now)
        case .breathing: SampleData.breathingSeries(days: days, now: now)
        }
    }

    private func note(_ points: [TrendPoint]) -> String {
        switch selected {
        case .hrv:
            "Die Fläche zeigt deinen Normalbereich von \(DisplayFormat.number(SampleData.hrvRange.lowerBound)) bis \(DisplayFormat.number(SampleData.hrvRange.upperBound)) ms."
        case .resting:
            Self.restingNote(points)
        case .sleep:
            "Die gestrichelte Linie zeigt dein Schlafziel von \(DisplayFormat.number(profile.sleepGoalHours, digits: 1)) h."
        case .strain:
            "Eigener Index, nur mit dir selbst vergleichbar."
        case .breathing:
            "Atemzüge pro Minute während des Schlafs."
        }
    }

    /// The latest resting heart rate against the baseline.
    private static func restingNote(_ points: [TrendPoint]) -> String {
        guard let last = points.compactMap(\.value).last else { return "Mittel der Nacht." }
        let difference = Int((last - SampleData.restingBaseline).rounded())
        if difference == 0 { return "Der letzte Ruhepuls entspricht deinem Basiswert." }
        let beats = abs(difference) == 1 ? "1 Schlag" : "\(abs(difference)) Schläge"
        return "Der letzte Ruhepuls liegt \(beats) pro Minute \(difference > 0 ? "über" : "unter") deinem Basiswert."
    }

    private static func latest(_ points: [TrendPoint], digits: Int) -> String {
        points.compactMap(\.value).last.map { DisplayFormat.number($0, digits: digits) } ?? "–"
    }

    private static func mean(_ points: [TrendPoint], digits: Int) -> String {
        let values = points.compactMap(\.value)
        guard !values.isEmpty else { return "–" }
        return DisplayFormat.number(values.reduce(0, +) / Double(values.count), digits: digits)
    }

    private static func unit(_ metric: Metric) -> String? {
        switch metric {
        case .hrv: "ms"
        case .resting, .breathing: "/min"
        case .sleep: "h"
        case .strain: nil
        }
    }

    private static func digits(_ metric: Metric) -> Int {
        switch metric {
        case .sleep, .breathing: 1
        case .hrv, .resting, .strain: 0
        }
    }
}

/// Line or bars per metric, kept while switching between them; sleep and strain start as bars.
private struct ChartModes {
    var hrv = ChartMode.line
    var resting = ChartMode.line
    var sleep = ChartMode.bars
    var strain = ChartMode.bars
    var breathing = ChartMode.line
}
