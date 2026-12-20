import SwiftUI

/// Sheet "Erholung": recovery with HRV and resting heart rate against the own range.
/// Sample values from `SampleData` until the evaluation exists.
struct RecoverySheet: View {
    let navigator: Navigator
    let onClose: () -> Void

    @Environment(\.palette) private var palette

    var body: some View {
        PageScroll {
            SheetHeader(title: "Erholung", onClose: onClose)
            SampleNotice()
            Text(SampleData.recoveryLabel)
                .serif(58)
                .foregroundStyle(palette.accent)
                .padding(.top, 14)
            Note("Das 7-Nächte-Mittel der HRV liegt in deinem Normalbereich, der Ruhepuls ist unauffällig.")
            RangeBlock(title: "HRV", topic: .hrv, value: SampleData.hrv, unit: "ms",
                       normal: SampleData.hrvRange, scale: 25...75)
                .padding(.top, 14)
            RangeBlock(title: "Ruhepuls", topic: .pulse, value: SampleData.restingHeartRate, unit: "/min",
                       normal: SampleData.restingRange, scale: 40...70)
            Note("Die Erholung hat drei Stufen. Sie liegt unter, in oder über deinem Normalbereich.")
            Button("HRV im Verlauf") { navigator.select(.hrv) }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, 18)
            PageFooter()
        }
    }
}

/// Sheet "Belastung heute": strain against the own average. The track reaches to twice the
/// average, so the mark of the average sits in the middle. Sample values from `SampleData`.
struct StrainSheet: View {
    let navigator: Navigator
    let onClose: () -> Void

    @Environment(\.palette) private var palette

    var body: some View {
        PageScroll {
            SheetHeader(title: "Belastung heute", onClose: onClose)
            SampleNotice()
            Text(DisplayFormat.number(SampleData.strain))
                .serif(58)
                .foregroundStyle(palette.accent)
                .padding(.top, 14)
            Note(comparison)
            Track(fraction: SampleData.strain / (2 * SampleData.strainAverage), mark: 0.5,
                  accessibilityText: "\(DisplayFormat.number(SampleData.strain)), dein Schnitt \(DisplayFormat.number(SampleData.strainAverage))")
                .accessibilityLabel("Belastung, die Markierung in der Mitte ist dein Schnitt")
            Note("Eigener Index, nur mit dir selbst vergleichbar. Einen wissenschaftlichen Zielwert gibt es nicht.")
            Button("Belastung im Verlauf") { navigator.select(.strain) }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, 18)
            PageFooter()
        }
    }

    private var comparison: String {
        let difference = SampleData.strain - SampleData.strainAverage
        let side = difference < 0 ? "unter" : "über"
        return "\(DisplayFormat.number(abs(difference))) Punkte \(side) deinem Schnitt von \(DisplayFormat.number(SampleData.strainAverage)). Die dunkle Markierung zeigt deinen Schnitt."
    }
}

/// Visible notice that the sheet shows sample values, with the dot of the page header.
private struct SampleNotice: View {
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(palette.sampleMark)
                .frame(width: 6, height: 6)
            Text("Beispielwerte")
                .font(.caption2.weight(.medium))
                .tracking(0.23)
        }
        .opacity(0.76)
        .accessibilityElement(children: .combine)
    }
}

/// Value of a topic against the own range (.card with .range of the layout).
private struct RangeBlock: View {
    let title: String
    let topic: Topic
    let value: Double
    let unit: String
    let normal: ClosedRange<Double>
    let scale: ClosedRange<Double>

    @Environment(\.palette) private var palette

    var body: some View {
        let low = DisplayFormat.number(normal.lowerBound)
        let high = DisplayFormat.number(normal.upperBound)
        Block {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                TopicTag(topic: topic, text: title)
                Spacer(minLength: 8)
                ValueText(value: DisplayFormat.number(value), unit: unit)
            }
            RangeBar(value: value, normal: normal, scale: scale, topic: topic,
                     accessibilityText: "\(title) \(DisplayFormat.number(value)) \(unit), dein Bereich \(low) bis \(high) \(unit)")
            Text("Dein Bereich liegt bei \(low)–\(high) \(unit).")
                .font(.note)
                .foregroundStyle(palette.muted)
        }
    }
}
