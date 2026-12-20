import BandKit
import SwiftUI

/// Übersicht: the day at a glance, every value jumps to its page or sheet. "Puls heute" shows
/// real values, everything else sample values until the evaluation exists; the goals come
/// from the profile.
struct OverviewView: View {
    let model: AppModel
    let profile: Profile
    let navigator: Navigator

    @Environment(\.palette) private var palette

    var body: some View {
        let now = Date()
        PageScroll {
            Cover(art: .overview) {
                PageHeader(date: now.formatted(.dateTime.weekday(.wide).day().month(.wide)),
                           sample: "Beispielwerte außer Puls", model: model, navigator: navigator)
                Text("Heute")
                    .serif(54)
                    .padding(.top, 8)
                    .accessibilityAddTraits(.isHeader)
            }
            recoveryRow
            sleepAndStrain
            pulseRow(now: now)
            SummaryRow(top: 10, bottom: 0) {
                HeroStats([
                    HeroStat(label: "HRV", value: DisplayFormat.number(SampleData.hrv), unit: "ms",
                             action: { navigator.select(.hrv) }),
                    HeroStat(label: "Ruhepuls", value: DisplayFormat.number(SampleData.restingHeartRate), unit: "/min",
                             action: { navigator.select(.resting) }),
                    HeroStat(label: "Atmung", value: DisplayFormat.number(SampleData.respiratoryRate, digits: 1),
                             unit: "/min", action: { navigator.select(.breathing) }),
                ])
            }
            movementRow(now: now)
            PageFooter()
        }
    }

    private var recoveryRow: some View {
        Button {
            navigator.show(.recovery)
        } label: {
            SummaryRow(top: 6) {
                Caption(symbol: Topic.recovery.symbol, tint: Theme.gold, text: "Erholung")
                HStack(spacing: 8) {
                    Text(SampleData.recoveryLabel)
                        .serif(32, relativeTo: .title)
                    Spacer(minLength: 8)
                    JumpArrow(size: 15)
                }
                .padding(.top, 4)
            }
        }
        .buttonStyle(.pressable)
    }

    private var sleepAndStrain: some View {
        SummaryRow {
            HStack(alignment: .top, spacing: 0) {
                Button {
                    navigator.open(.night)
                } label: {
                    PairCell(symbol: Topic.sleep.symbol, tint: Topic.sleep.color, title: "Schlaf",
                             value: DisplayFormat.hoursMinutes(SampleData.sleepMinutes),
                             detail: "Ziel \(DisplayFormat.number(profile.sleepGoalHours, digits: 1)) h")
                        .padding(.trailing, 20)
                }
                .buttonStyle(.pressable)
                Button {
                    navigator.show(.strain)
                } label: {
                    PairCell(symbol: Topic.strain.symbol, tint: Topic.strain.color, title: "Belastung",
                             value: DisplayFormat.number(SampleData.strain),
                             detail: "Dein Schnitt \(DisplayFormat.number(SampleData.strainAverage))")
                        .padding(.leading, 20)
                }
                .buttonStyle(.pressable)
                .overlay(alignment: .leading) {
                    Rectangle()
                        .fill(palette.rule)
                        .frame(width: 1)
                        .accessibilityHidden(true)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func pulseRow(now: Date) -> some View {
        let today = heartOfToday(now: now)
        return Button {
            navigator.openDay(.pulse)
        } label: {
            SummaryRow {
                HStack(spacing: 13) {
                    VStack(alignment: .leading, spacing: 0) {
                        Caption(symbol: "waveform.path.ecg", tint: Topic.pulse.color, text: "Puls heute")
                        pulseValue(today)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if let today {
                        trace(today, now: now)
                    }
                    JumpArrow(size: 14)
                }
            }
        }
        .buttonStyle(.pressable)
    }

    /// Latest minute value with "jetzt" or its time, or why there is none yet.
    @ViewBuilder
    private func pulseValue(_ today: HeartDaySummary?) -> some View {
        if let today, let latest = today.latest {
            let muted = palette.muted
            TimelineView(.everyMinute) { context in
                VStack(alignment: .leading, spacing: 0) {
                    ValueText(value: DisplayFormat.number(latest.median), unit: "/min")
                        .padding(.vertical, 4)
                    Text(today.isCurrent(at: context.date) ? "jetzt" : "um \(DisplayFormat.time(latest.start)) Uhr")
                        .font(.legend)
                        .foregroundStyle(muted)
                }
            }
        } else if model.derivingHeartRates {
            HStack(spacing: 8) {
                ProgressView()
                    .tint(palette.muted)
                Text("Pulswerte werden berechnet")
            }
            .font(.subheadline.weight(.medium))
            .padding(.top, 8)
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Text("Noch keine Pulswerte heute")
                    .font(.subheadline.weight(.medium))
                Text("Sie erscheinen nach dem nächsten Sync mit dem Armband.")
                    .font(.legend)
                    .foregroundStyle(palette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 8)
        }
    }

    /// Hourly means of today up to now as a small curve (.trace).
    private func trace(_ today: HeartDaySummary, now: Date) -> some View {
        let values = today.hours.filter { $0.start <= now }.map(\.mean)
        let present = values.compactMap { $0 }
        let range = present.min().map { low in
            " von \(DisplayFormat.number(low)) bis \(DisplayFormat.number(present.max() ?? low))"
        } ?? ""
        return Sparkline(values: values)
            .foregroundStyle(Topic.pulse.color)
            .frame(maxWidth: 165)
            .frame(height: 54)
            .accessibilityElement()
            .accessibilityLabel("Puls im Tagesverlauf, Mittel je Stunde\(range)")
    }

    private func movementRow(now: Date) -> some View {
        let done = SampleData.movementThisWeek(now: now).compactMap(\.value).reduce(0, +)
        let goal = profile.weeklyActivityGoalMinutes
        let missing = Double(goal) - done
        return Button {
            navigator.openDay(.movement)
        } label: {
            SummaryRow {
                Caption(symbol: Topic.movement.symbol, tint: Theme.gold, text: "Bewegung diese Woche", jumps: true)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(DisplayFormat.number(done)) von \(goal) min")
                        .font(.title3.monospacedDigit())
                    Spacer(minLength: 8)
                    Text(missing > 0 ? "Noch \(DisplayFormat.number(missing)) min" : "Ziel erreicht")
                        .font(.note)
                        .foregroundStyle(palette.muted)
                }
                .padding(.top, 6)
                Track(fraction: done / Double(max(goal, 1)), tint: Theme.gold, rounded: true)
            }
        }
        .buttonStyle(.pressable)
    }

    /// Today's summary, nil if there is none for today or it holds no minute values yet.
    private func heartOfToday(now: Date) -> HeartDaySummary? {
        guard let heart = model.heartToday, heart.minutes > 0,
              heart.hours.first?.start == Calendar.current.startOfDay(for: now) else { return nil }
        return heart
    }
}

/// Row of the summary (.summary > *): room above and below, hairline below.
private struct SummaryRow<Content: View>: View {
    var top: CGFloat = 17
    var bottom: CGFloat = 17
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, top)
        .padding(.bottom, bottom)
        .overlay(alignment: .bottom) { Hairline() }
    }
}

/// Symbol in its colour and title of a summary row (.summary .caption), optionally with the
/// jump arrow at the end.
private struct Caption: View {
    let symbol: String
    let tint: Color
    let text: String
    var jumps = false

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            Text(text)
                .foregroundStyle(Theme.caption)
            if jumps {
                Spacer(minLength: 4)
                JumpArrow(size: 13)
            }
        }
        .font(.subheadline.weight(.medium))
    }
}

/// One half of the pair Schlaf and Belastung (.summary .pair).
private struct PairCell: View {
    let symbol: String
    let tint: Color
    let title: String
    let value: String
    let detail: String

    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Caption(symbol: symbol, tint: tint, text: title, jumps: true)
            ValueText(value: value)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.top, 6)
                .padding(.bottom, 2)
            Text(detail)
                .font(.legend)
                .foregroundStyle(palette.muted)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// Diagonal arrow of a jump (.jump, .arrow).
private struct JumpArrow: View {
    let size: CGFloat

    @Environment(\.palette) private var palette

    var body: some View {
        Image(systemName: "arrow.up.right")
            .font(.system(size: size, weight: .medium))
            .foregroundStyle(palette.muted)
            .accessibilityHidden(true)
    }
}
