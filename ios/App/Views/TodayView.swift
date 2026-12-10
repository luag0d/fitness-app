import BandKit
import SwiftUI

/// Overview of the day. Until the evaluation exists, all numbers are sample values; the
/// goals come from the real profile.
struct TodayView: View {
    let profile: Profile
    let onOpenSleep: () -> Void
    let onOpenSettings: () -> Void

    @State private var pulseMode: ChartMode = .line
    @State private var movementMode: ChartMode = .bars

    var body: some View {
        let now = Date()
        ScreenScroll {
            ScreenHeader(subtitle: now.formatted(.dateTime.weekday(.wide).day().month(.wide)), title: "Heute") {
                Button(action: onOpenSettings) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Theme.text)
                        .frame(width: 44, height: 44)
                        .background(Theme.card, in: Circle())
                }
                .accessibilityLabel("Einstellungen")
            }
            SampleNotice()
            HeroCard(topic: .recovery, label: "Erholung", value: SampleData.recoveryLabel, badge: "7 Nächte") {
                RecoveryScale(position: 1)
            }
            HStack(alignment: .top, spacing: Theme.spacing) {
                Button(action: onOpenSleep) {
                    MetricTile(label: "Schlaf", value: DisplayFormat.hoursMinutes(SampleData.sleepMinutes),
                               topic: .sleep, detail: "Ziel \(DisplayFormat.number(profile.sleepGoalHours, digits: 1)) h",
                               progress: Double(SampleData.sleepMinutes) / (profile.sleepGoalHours * 60))
                }
                .buttonStyle(.plain)
                MetricTile(label: "Belastung", value: DisplayFormat.number(SampleData.strain), topic: .strain,
                           detail: "dein Schnitt \(DisplayFormat.number(SampleData.strainAverage))",
                           progress: SampleData.strain / 100)
            }
            .fixedSize(horizontal: false, vertical: true)
            pulseCard(now: now)
            movementCard(now: now)
            HStack(alignment: .top, spacing: Theme.spacing) {
                RangeTile(topic: .recovery, label: "HRV", value: SampleData.hrv, unit: "ms",
                          normal: SampleData.hrvRange, scale: 25...75,
                          detail: "dein Bereich \(DisplayFormat.number(SampleData.hrvRange.lowerBound))–\(DisplayFormat.number(SampleData.hrvRange.upperBound))")
                RangeTile(topic: .pulse, label: "Ruhepuls", value: SampleData.restingHeartRate, unit: "/min",
                          normal: SampleData.restingRange, scale: 40...70,
                          detail: "Baseline \(DisplayFormat.number(SampleData.restingBaseline))")
            }
            .fixedSize(horizontal: false, vertical: true)
            activationCard
            FootNote(text: "Eigene Näherungen, kein Medizinprodukt.")
        }
    }

    private func pulseCard(now: Date) -> some View {
        Card(spacing: 8) {
            HStack {
                TopicLabel(topic: .pulse, text: "Puls heute")
                Spacer()
                ChartModeToggle(mode: $pulseMode)
            }
            ValueText(value: "\(SampleData.pulseNow)", unit: "/min jetzt")
            TrendChart(points: SampleData.pulseToday(now: now), topic: .pulse, mode: pulseMode, axis: .hours,
                       height: 100, accessibilityText: "Puls im Tagesverlauf, Beispielwerte")
            HStack(spacing: 8) {
                Pill(text: "Tief \(SampleData.pulseLow)")
                Pill(text: "Mittel \(SampleData.pulseMean)")
                Pill(text: "Hoch \(SampleData.pulseHigh)")
            }
            .padding(.top, 4)
        }
    }

    private func movementCard(now: Date) -> some View {
        let points = SampleData.movementThisWeek(now: now)
        let done = points.compactMap(\.value).reduce(0, +)
        let goal = Double(profile.weeklyActivityGoalMinutes)
        return Card {
            CardHeader(topic: .strain, title: "Bewegung diese Woche", pill: "Ziel \(profile.weeklyActivityGoalMinutes) min")
            HStack {
                ValueText(value: DisplayFormat.number(done), unit: "von \(profile.weeklyActivityGoalMinutes) min")
                Spacer()
                ChartModeToggle(mode: $movementMode)
            }
            StepBar(fraction: done / goal, color: Theme.coral, height: 10)
            TrendChart(points: points, topic: .strain, mode: movementMode, height: 90,
                       accessibilityText: "Bewegung pro Tag dieser Woche, Beispielwerte")
        }
    }

    private var activationCard: some View {
        Card {
            CardHeader(topic: .notice, title: "Aktivierung in Ruhe", pill: "vorläufig")
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Nachmittags erhöht")
                    .font(.cardHeadline)
                    .foregroundStyle(Theme.text)
                Text("+6 /min über normal")
                    .font(.label)
                    .foregroundStyle(Theme.secondary)
            }
            ActivationStrip(cells: SampleData.activation, labels: ["7", "10", "13", "16", "19", "21"],
                            accessibilityText: "Aktivierung von 7 bis 21 Uhr, Beispielwerte: erhöht am frühen Nachmittag")
            CardNote(text: "Zeigt körperliche Aktivierung, kein Gefühl. Auch Essen, Hitze oder ein Infekt heben den Wert.")
        }
    }
}

/// Three segments below, in and above the personal normal range.
private struct RecoveryScale: View {
    /// 0 below, 1 normal, 2 above.
    let position: Int

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { index in
                    Capsule()
                        .fill(index == position ? Theme.onColor : Theme.onColor.opacity(0.18))
                        .frame(height: 8)
                }
            }
            HStack {
                label("unter Normal", index: 0)
                Spacer()
                label("Normal", index: 1)
                Spacer()
                label("über Normal", index: 2)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(["unter Normal", "Normal", "über Normal"][position])
    }

    private func label(_ text: String, index: Int) -> some View {
        Text(text)
            .font(.system(.caption2, design: .rounded, weight: index == position ? .heavy : .bold))
            .opacity(index == position ? 1 : 0.7)
    }
}

/// Tile with a value against the personal range.
private struct RangeTile: View {
    let topic: Topic
    let label: String
    let value: Double
    let unit: String
    let normal: ClosedRange<Double>
    let scale: ClosedRange<Double>
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TopicLabel(topic: topic, text: label)
            ValueText(value: DisplayFormat.number(value), unit: unit)
            RangeBar(value: value, normal: normal, scale: scale, topic: topic,
                     accessibilityText: "\(label) \(DisplayFormat.number(value)) \(unit), \(detail)")
            Text(detail)
                .font(.note)
                .foregroundStyle(Theme.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(16)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous))
    }
}

/// Scrolling screen with the spacing of the layout.
struct ScreenScroll<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.spacing) {
                content
            }
            .padding(.horizontal, Theme.screenPadding)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .background(Theme.background)
    }
}
