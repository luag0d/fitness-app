import BandKit
import SwiftUI

/// Tag: recovery, pulse today, strain, movement and activation at rest. "Puls heute" shows
/// real values, everything else sample values until the evaluation exists; the weekly goal
/// comes from the profile.
struct TodayView: View {
    let model: AppModel
    let profile: Profile
    /// Section to scroll to after a jump from another page; set back to nil once done.
    @Binding var anchor: DayAnchor?
    let navigator: Navigator

    @State private var pulseMode: ChartMode = .line
    @State private var movementMode: ChartMode = .bars
    @Environment(\.palette) private var palette

    var body: some View {
        let now = Date()
        ScrollViewReader { proxy in
            PageScroll {
                Cover(art: .day) {
                    PageHeader(date: now.formatted(.dateTime.weekday(.wide).day().month(.wide)),
                               sample: "Beispielwerte außer Puls", model: model, navigator: navigator)
                    CoverLead(eyebrow: "Erholung", action: { navigator.show(.recovery) }) {
                        Text(SampleData.recoveryLabel)
                            .serif(58)
                    }
                }
                HeroStats([
                    HeroStat(label: "Schlaf", value: DisplayFormat.hoursMinutes(SampleData.sleepMinutes),
                             action: { navigator.open(.night) }),
                    HeroStat(label: "HRV", value: DisplayFormat.number(SampleData.hrv), unit: "ms",
                             action: { navigator.select(.hrv) }),
                    HeroStat(label: "Ruhepuls", value: DisplayFormat.number(SampleData.restingHeartRate), unit: "/min",
                             action: { navigator.select(.resting) }),
                ])
                pulseBlock(now: now)
                    .id(DayAnchor.pulse)
                strainBlock
                movementBlock(now: now)
                    .id(DayAnchor.movement)
                activationBlock
                PageFooter()
            }
            .background {
                AnchorScroll(anchor: $anchor, proxy: proxy)
            }
        }
    }

    private func pulseBlock(now: Date) -> some View {
        let today = heartOfToday(now: now)
        return Block(hasTool: today != nil) {
            HStack(spacing: 8) {
                TopicTag(topic: .pulse, text: "Puls heute", symbol: "waveform.path.ecg")
                Spacer(minLength: 8)
                if today != nil {
                    ChartModeToggle(mode: $pulseMode)
                }
            }
            if let today, let latest = today.latest, let low = today.low, let mean = today.mean,
               let high = today.high {
                let muted = palette.muted
                TimelineView(.everyMinute) { context in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        ValueText(value: DisplayFormat.number(latest.median), unit: "/min", font: .number)
                        Text(today.isCurrent(at: context.date) ? "jetzt" : "um \(DisplayFormat.time(latest.start)) Uhr")
                            .font(.note)
                            .foregroundStyle(muted)
                    }
                }
                TrendChart(points: today.hours.map(Self.trendPoint),
                           topic: .pulse, mode: pulseMode, axis: .hours, unit: "/min", scale: 40...140,
                           showsArea: true,
                           accessibilityText: "Puls im Tagesverlauf, Mittel je Stunde mit tiefster und höchster Minute, tief \(DisplayFormat.number(low)), hoch \(DisplayFormat.number(high))")
                Legend(items: [(Topic.pulse.color, "Mittel je Stunde"),
                               (Topic.pulse.color.opacity(0.35), "tiefste bis höchste Minute")])
                    .padding(.top, 8)
                    .accessibilityHidden(true)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    QuickStat(label: "Tief", value: low)
                    Spacer(minLength: 6)
                    QuickStat(label: "Mittel", value: mean)
                    Spacer(minLength: 6)
                    QuickStat(label: "Hoch", value: high)
                }
                .padding(.top, 16)
            } else if model.derivingHeartRates {
                HStack(spacing: 10) {
                    ProgressView()
                        .tint(palette.muted)
                    Text("Pulswerte werden berechnet")
                        .font(.heading)
                }
                .padding(.top, 14)
                Note("Die App arbeitet die gespeicherten Daten durch. Nach einem Update kann das ein paar Minuten dauern, der heutige Tag kommt zuletzt.")
            } else {
                Text("Noch keine Pulswerte heute")
                    .font(.heading)
                    .padding(.top, 14)
                Note("Sie erscheinen nach dem nächsten Sync mit dem Armband.")
            }
        }
    }

    /// Strain against the own average: the track reaches twice the average, the mark sits
    /// at the average.
    private var strainBlock: some View {
        Block(action: { navigator.show(.strain) }) {
            HStack(spacing: 8) {
                TopicTag(topic: .strain, text: "Belastung")
                Spacer(minLength: 8)
                HStack(spacing: 6) {
                    Text("Dein Schnitt \(DisplayFormat.number(SampleData.strainAverage))")
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 13, weight: .medium))
                        .accessibilityHidden(true)
                }
                .font(.subheadline)
            }
            ValueText(value: DisplayFormat.number(SampleData.strain))
                .padding(.top, 14)
            Track(fraction: SampleData.strain / (2 * SampleData.strainAverage), mark: 0.5,
                  accessibilityText: "\(DisplayFormat.number(SampleData.strain)), dein Schnitt \(DisplayFormat.number(SampleData.strainAverage))")
        }
    }

    private func movementBlock(now: Date) -> some View {
        let points = SampleData.movementThisWeek(now: now)
        let done = points.compactMap(\.value).reduce(0, +)
        let goal = Double(profile.weeklyActivityGoalMinutes)
        return Block(hasTool: true) {
            HStack(spacing: 8) {
                TopicTag(topic: .movement, text: "Bewegung")
                Spacer(minLength: 8)
                ChartModeToggle(mode: $movementMode)
            }
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                ValueText(value: DisplayFormat.number(done), unit: "von \(profile.weeklyActivityGoalMinutes) min")
                Text("Diese Woche")
                    .font(.note)
                    .foregroundStyle(palette.muted)
            }
            TrendChart(points: points, topic: .movement, mode: movementMode, unit: "min",
                       accessibilityText: "Bewegungsminuten pro Tag dieser Woche, Beispielwerte")
            Note(done >= goal ? "Wochenziel erreicht." : "Noch \(DisplayFormat.number(goal - done)) min bis zum Wochenziel.")
        }
    }

    private var activationBlock: some View {
        Block {
            TopicTag(topic: .pulse, text: "Aktivierung in Ruhe", symbol: "waveform.path.ecg")
            Text("Nachmittags erhöht")
                .font(.heading)
                .padding(.top, 14)
            Text("\(SampleData.activationAboveUsual) Schläge pro Minute über deinem üblichen Wert um diese Zeit")
                .font(.note)
                .foregroundStyle(palette.muted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
            ActivationStrip(cells: SampleData.activation, labels: ["7 Uhr", "10", "13", "16", "19", "21"],
                            accessibilityText: "Aktivierung in Ruhe von 7 bis 21 Uhr, Beispielwerte: ab 13 Uhr erhöht, von 13:30 bis 14:30 Uhr stark erhöht")
            Note("Auch Essen, Alkohol, Training oder ein Infekt heben den Puls in Ruhe.")
        }
    }

    /// Point of one hour: mean of its minute values, range from the lowest to the highest
    /// minute, so a short run shows up even if the mean stays low.
    private static func trendPoint(_ hour: HeartHour) -> TrendPoint {
        let range = hour.low.flatMap { low in hour.high.map { high in low...max(low, high) } }
        return TrendPoint(date: hour.start, value: hour.mean, range: range)
    }

    /// Today's summary, nil if there is none for today or it holds no minute values yet.
    private func heartOfToday(now: Date) -> HeartDaySummary? {
        guard let heart = model.heartToday, heart.minutes > 0,
              heart.hours.first?.start == Calendar.current.startOfDay(for: now) else { return nil }
        return heart
    }
}

/// Scrolls Tag to the section another page jumped to once the page is on screen, then clears
/// the request. Holds the proxy as a property, so the task captures only this view.
private struct AnchorScroll: View {
    @Binding var anchor: DayAnchor?
    let proxy: ScrollViewProxy

    var body: some View {
        Color.clear
            .task(id: anchor) {
                guard let target = anchor else { return }
                proxy.scrollTo(target, anchor: .top)
                anchor = nil
            }
    }
}

/// Low, mean or high of the pulse today (.quickstats).
private struct QuickStat: View {
    let label: String
    let value: Double

    @Environment(\.palette) private var palette

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(label)
                .font(.note)
                .foregroundStyle(palette.muted)
            Text(DisplayFormat.number(value))
                .font(.title3.weight(.medium).monospacedDigit())
        }
        .accessibilityElement(children: .combine)
    }
}
