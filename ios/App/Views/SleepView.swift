import BandKit
import SwiftUI

/// Nacht: the last night. Sample values until the sleep detection exists; the sleep goal
/// comes from the profile.
struct SleepView: View {
    let model: AppModel
    let profile: Profile
    let navigator: Navigator

    @Environment(\.palette) private var palette

    var body: some View {
        let now = Date()
        let segments = SampleData.sleepSegments
        let window = segments.reduce(0) { $0 + $1.minutes }
        let calendar = Calendar.current
        let start = calendar.date(bySettingHour: SampleData.bedtime.hour, minute: SampleData.bedtime.minute, second: 0,
                                  of: calendar.date(byAdding: .day, value: -1, to: now) ?? now) ?? now
        let end = start.addingTimeInterval(Double(window) * 60)
        let span = "\(DisplayFormat.time(start)) bis \(DisplayFormat.time(end))"
        // Five times spread evenly over the window, like the axis below the timeline.
        let labels = (0...4).map { DisplayFormat.time(start.addingTimeInterval(Double(window * 15 * $0))) }
        PageScroll {
            Cover(art: .night) {
                PageHeader(date: "Nacht auf \(now.formatted(.dateTime.weekday(.wide)))",
                           sample: "Beispielwerte", model: model, navigator: navigator)
                CoverLead(eyebrow: "Geschlafen", action: { navigator.select(.sleep) }) {
                    SerifDuration(minutes: SampleData.sleepMinutes)
                }
            }
            HeroStats([
                HeroStat(label: "Effizienz", value: "\(SampleData.sleepEfficiency)", unit: "%"),
                HeroStat(label: "Wachzeit", value: "\(SampleData.awakeMinutes)", unit: "min"),
                HeroStat(label: "Aufwachen", value: "\(SampleData.awakenings)", unit: "Mal"),
            ])
            Block {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Verlauf der Nacht")
                        .font(.heading)
                        .accessibilityAddTraits(.isHeader)
                    Text("Schlaffenster \(DisplayFormat.hoursMinutes(window)) · \(span)")
                        .font(.note)
                        .foregroundStyle(palette.muted)
                }
                SleepTimeline(segments: segments, labels: labels,
                              accessibilityText: "Verlauf der Nacht, Beispielwerte: Schlaffenster \(span), \(Self.awakeText(segments))")
            }
            goalBlock
            Block {
                Text("Werte der Nacht")
                    .font(.heading)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.bottom, 6)
                nightRow("Ruhepuls", value: "\(DisplayFormat.number(SampleData.restingHeartRate)) /min", metric: .resting,
                         showsRule: false)
                nightRow("HRV", value: "\(DisplayFormat.number(SampleData.hrv)) ms", metric: .hrv)
                nightRow("Atmung", value: "\(DisplayFormat.number(SampleData.respiratoryRate, digits: 1)) /min",
                         metric: .breathing)
            }
            Block {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("Regelmäßigkeit")
                        .font(.heading)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 8)
                    Text("7 Nächte")
                        .font(.note)
                        .foregroundStyle(palette.muted)
                }
                SleepWindowChart(nights: SampleData.sleepWindows(now: now),
                                 accessibilityText: "Schlaffenster der letzten sieben Nächte, Beispielwerte")
                Note("Deine Einschlafzeit schwankt um \(SampleData.onsetSpreadMinutes) Minuten.")
            }
            PageFooter()
        }
    }

    /// Sleep against the goal of the profile; opens the profile.
    private var goalBlock: some View {
        let goal = max(Int((profile.sleepGoalHours * 60).rounded()), 1)
        let missing = goal - SampleData.sleepMinutes
        return Block(action: { navigator.show(.profile) }) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Schlafziel \(DisplayFormat.number(profile.sleepGoalHours, digits: 1)) h")
                    .font(.heading)
                Spacer(minLength: 8)
                HStack(spacing: 4) {
                    Text(missing > 0 ? "\(DisplayFormat.hoursMinutes(missing)) fehlen" : "Ziel erreicht")
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 11, weight: .semibold))
                        .accessibilityHidden(true)
                }
                .font(.note)
                .foregroundStyle(palette.muted)
            }
            Track(fraction: Double(SampleData.sleepMinutes) / Double(goal))
        }
    }

    /// Value of the night that jumps to its metric on Analyse.
    private func nightRow(_ label: String, value: String, metric: Metric, showsRule: Bool = true) -> some View {
        Button {
            navigator.select(metric)
        } label: {
            ListRow(label: label, showsRule: showsRule) {
                HStack(spacing: 6) {
                    Text(value)
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 12, weight: .semibold))
                        .accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(.pressable)
    }

    /// "3 Wachphasen von 9, 22 und 15 Minuten" for VoiceOver.
    private static func awakeText(_ segments: [SleepSegment]) -> String {
        let awake = segments.filter { !$0.asleep }.map { "\($0.minutes)" }
        guard let last = awake.last else { return "keine Wachphasen" }
        let list = awake.count == 1 ? last : "\(awake.dropLast().joined(separator: ", ")) und \(last)"
        return "\(awake.count) \(awake.count == 1 ? "Wachphase" : "Wachphasen") von \(list) Minuten"
    }
}

/// Hours and minutes in large serif digits with small units like the lead of the layout.
private struct SerifDuration: View {
    let minutes: Int

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("\(minutes / 60)")
                .serif(58)
            Text("h")
                .font(.title2)
            Text("\(minutes % 60)")
                .serif(58)
            Text("min")
                .font(.title2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(DisplayFormat.hoursMinutes(minutes))
    }
}
