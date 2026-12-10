import BandKit
import SwiftUI

/// Values over 7, 28 or 90 days. Sample values until the evaluation exists; the sleep
/// goal comes from the profile.
struct TrendsView: View {
    let profile: Profile

    @State private var days = 28

    var body: some View {
        let now = Date()
        let start = Calendar.current.date(byAdding: .day, value: -(days - 1), to: now) ?? now
        let hrv = SampleData.hrvSeries(days: days, now: now)
        let resting = SampleData.restingSeries(days: days, now: now)
        let sleep = SampleData.sleepHoursSeries(days: days, now: now)
        let strain = SampleData.strainSeries(days: days, now: now)
        let breathing = SampleData.breathingSeries(days: days, now: now)
        ScreenScroll {
            ScreenHeader(subtitle: "\(start.formatted(.dateTime.day().month(.wide))) bis \(now.formatted(.dateTime.day().month(.wide)))",
                         title: "Verlauf")
            SegmentedControl(options: [(7, "7 Tage"), (28, "28 Tage"), (90, "90 Tage")], selection: $days, label: "Zeitraum")
            SampleNotice()
            TrendCard(topic: .recovery, title: "HRV", pill: "im Normalbereich",
                      value: latest(hrv), unit: "ms", points: hrv, normalRange: SampleData.hrvRange,
                      note: "Fläche: dein Normalbereich")
            TrendCard(topic: .pulse, title: "Ruhepuls",
                      pill: "\(signed(SampleData.restingHeartRate - SampleData.restingBaseline)) zur Baseline",
                      value: latest(resting), unit: "/min", points: resting, note: "Mittel der Nacht")
            TrendCard(topic: .sleep, title: "Schlafdauer", pill: "Ziel \(DisplayFormat.number(profile.sleepGoalHours, digits: 1)) h",
                      value: mean(sleep, digits: 1), unit: "h im Mittel", points: sleep, goal: profile.sleepGoalHours,
                      note: "Gestrichelt: dein Schlafziel", initialMode: .bars)
            TrendCard(topic: .strain, title: "Belastung", pill: "7 Tage: \(DisplayFormat.number(sum(strain.suffix(7))))",
                      value: mean(strain), unit: "im Mittel", points: strain,
                      note: "Eigener Index, nur mit dir selbst vergleichbar", initialMode: .bars)
            TrendCard(topic: .breathing, title: "Atmung im Schlaf", pill: "stabil",
                      value: latest(breathing, digits: 1), unit: "/min", points: breathing,
                      note: "Ein Anstieg kann auf einen Infekt hinweisen")
            FootNote(text: "Eigene Näherungen, kein Medizinprodukt.")
        }
    }

    private func latest(_ points: [TrendPoint], digits: Int = 0) -> String {
        points.last?.value.map { DisplayFormat.number($0, digits: digits) } ?? "–"
    }

    private func mean(_ points: [TrendPoint], digits: Int = 0) -> String {
        let values = points.compactMap(\.value)
        guard !values.isEmpty else { return "–" }
        return DisplayFormat.number(values.reduce(0, +) / Double(values.count), digits: digits)
    }

    private func sum(_ points: ArraySlice<TrendPoint>) -> Double {
        points.compactMap(\.value).reduce(0, +)
    }

    private func signed(_ value: Double) -> String {
        value > 0 ? "+\(DisplayFormat.number(value))" : DisplayFormat.number(value)
    }
}

/// Card with heading, current value, chart and a note; bars or line per card.
private struct TrendCard: View {
    let topic: Topic
    let title: String
    let pill: String?
    let value: String
    let unit: String
    let points: [TrendPoint]
    var normalRange: ClosedRange<Double>?
    var goal: Double?
    let note: String

    @State private var mode: ChartMode

    init(topic: Topic, title: String, pill: String?, value: String, unit: String, points: [TrendPoint],
         normalRange: ClosedRange<Double>? = nil, goal: Double? = nil, note: String, initialMode: ChartMode = .line) {
        self.topic = topic
        self.title = title
        self.pill = pill
        self.value = value
        self.unit = unit
        self.points = points
        self.normalRange = normalRange
        self.goal = goal
        self.note = note
        _mode = State(initialValue: initialMode)
    }

    var body: some View {
        Card {
            CardHeader(topic: topic, title: title, pill: pill)
            HStack {
                ValueText(value: value, unit: unit)
                Spacer()
                ChartModeToggle(mode: $mode)
            }
            TrendChart(points: points, topic: topic, mode: mode, normalRange: normalRange, goal: goal,
                       accessibilityText: "\(title) über \(points.count) Tage, Beispielwerte")
            CardNote(text: note)
        }
    }
}
