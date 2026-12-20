import SwiftUI

/// Section of a page (.block): hairline on top, room above and below, no card. With an action
/// the whole block is one button; then it must not hold other buttons.
struct Block<Content: View>: View {
    /// Less room on top, for a first row with a 44 pt tool such as `ChartModeToggle`.
    var hasTool = false
    var action: (() -> Void)? = nil
    @ViewBuilder var content: Content

    var body: some View {
        let block = VStack(alignment: .leading, spacing: 0) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, hasTool ? 13 : 19)
        .padding(.bottom, 22)
        .overlay(alignment: .top) { Hairline() }
        if let action {
            Button(action: action) { block }
                .buttonStyle(.pressable)
        } else {
            block
        }
    }
}

/// 1 pt line in the rule colour of the palette.
struct Hairline: View {
    @Environment(\.palette) private var palette

    var body: some View {
        Rectangle()
            .fill(palette.rule)
            .frame(height: 1)
            .accessibilityHidden(true)
    }
}

/// Value with a smaller unit behind it on the same baseline (.value, .number with .unit).
struct ValueText: View {
    let value: String
    var unit: String? = nil
    var font: Font = .value
    /// Colour of the unit; the grey of the palette if nil.
    var unitColor: Color? = nil

    @Environment(\.palette) private var palette

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(value)
                .font(font)
                .tracking(-0.8)
            if let unit {
                Text(unit)
                    .font(.unit)
                    .foregroundStyle(unitColor ?? palette.muted)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Explanation below a chart or value (.note).
struct Note: View {
    let text: String

    @Environment(\.palette) private var palette

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.note)
            .foregroundStyle(palette.muted)
            .lineSpacing(4)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 12)
    }
}

/// Small uppercase heading above a list (.section).
struct SectionTitle: View {
    let text: String

    @Environment(\.palette) private var palette

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .eyebrow()
            .foregroundStyle(palette.muted)
            .padding(.top, 20)
            .padding(.bottom, 6)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Symbol in the colour of the topic plus title (.tag), the heading of a block.
struct TopicTag: View {
    let topic: Topic
    let text: String
    /// Replaces the symbol of the topic, e.g. "waveform.path.ecg" for "Puls heute".
    var symbol: String? = nil

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol ?? topic.symbol)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(topic.color)
                .accessibilityHidden(true)
            Text(text)
                .font(.tag)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// One value of `HeroStats`.
struct HeroStat {
    let label: String
    let value: String
    var unit: String? = nil
    /// Jump to a page or metric; shows an arrow next to the label.
    var action: (() -> Void)? = nil
}

/// Three values side by side with hairlines between them (.heroStats), below the cover.
struct HeroStats: View {
    let items: [HeroStat]

    @Environment(\.palette) private var palette

    init(_ items: [HeroStat]) {
        self.items = items
    }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                cell(item)
                    .padding(.leading, index > 0 ? 16 : 0)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .overlay(alignment: .leading) {
                        if index > 0 {
                            Rectangle()
                                .fill(palette.rule)
                                .frame(width: 1)
                                .accessibilityHidden(true)
                        }
                    }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, 7)
        .padding(.bottom, 23)
    }

    @ViewBuilder private func cell(_ item: HeroStat) -> some View {
        let content = VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Text(item.label)
                if item.action != nil {
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 10, weight: .semibold))
                        .accessibilityHidden(true)
                }
            }
            .font(.note)
            .foregroundStyle(Theme.caption)
            ValueText(value: item.value, unit: item.unit, unitColor: Theme.caption)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        if let action = item.action {
            Button(action: action) { content }
                .buttonStyle(.pressable)
        } else {
            content
                .accessibilityElement(children: .combine)
        }
    }
}

/// Bar towards a value (.track). The optional mark shows a reference such as the own average.
struct Track: View {
    /// 0...1; larger values fill the whole track.
    let fraction: Double
    /// 0...1, position of the mark.
    var mark: Double? = nil
    /// Fill; the accent of the palette if nil.
    var tint: Color? = nil
    /// Slimmer, rounded track of the summary on Übersicht (.summary .track).
    var rounded = false
    /// Spoken value; nil reads the fill as percent. Needed where the track is not a share
    /// of a goal, e.g. strain against twice the own average.
    var accessibilityText: String? = nil

    @Environment(\.palette) private var palette

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: rounded ? 4 : 0, style: .continuous)
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .leading) {
                shape.fill(palette.rule)
                shape.fill(tint ?? palette.accent)
                    .frame(width: width * Self.clamped(fraction))
            }
            .overlay(alignment: .leading) {
                if let mark {
                    Rectangle()
                        .fill(palette.text)
                        .frame(width: 2, height: 11)
                        .offset(x: width * Self.clamped(mark) - 1)
                }
            }
        }
        .frame(height: rounded ? 4 : 5)
        .padding(.top, rounded ? 12 : 14)
        .accessibilityElement()
        .accessibilityValue(accessibilityText ?? "\(Int((Self.clamped(fraction) * 100).rounded())) Prozent")
    }

    private static func clamped(_ value: Double) -> Double {
        min(max(value, 0), 1)
    }
}

/// Row of the metric list on Analyse (.metric): title, small curve, latest value, a check mark
/// when selected, otherwise an arrow. The selected row takes the accent.
struct MetricRow: View {
    let title: String
    let values: [Double?]
    let value: String
    var unit: String? = nil
    let selected: Bool
    let action: () -> Void

    @Environment(\.palette) private var palette

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, alignment: .leading)
                Sparkline(values: values)
                    .frame(width: 74, height: 25)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(value)
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                    if let unit {
                        Text(unit)
                            .font(.note)
                            .foregroundStyle(selected ? palette.accent : palette.muted)
                    }
                }
                .lineLimit(1)
                .frame(minWidth: 84, alignment: .trailing)
                Image(systemName: selected ? "checkmark" : "arrow.up.right")
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 14)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(selected ? palette.accent : palette.text)
            .padding(.vertical, 14)
            .frame(minHeight: 44)
            .overlay(alignment: .bottom) { Hairline() }
        }
        .buttonStyle(.pressable)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Small curve without axes (.metric svg) in the current foreground colour; nil leaves a gap.
struct Sparkline: View {
    let values: [Double?]

    var body: some View {
        SparklineShape(values: values)
            .stroke(style: StrokeStyle(lineWidth: values.count > 28 ? 1 : 1.55, lineCap: .round, lineJoin: .round))
            .accessibilityHidden(true)
    }
}

private struct SparklineShape: Shape {
    let values: [Double?]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let present = values.compactMap { $0 }
        guard values.count > 1, let low = present.min(), let high = present.max() else { return path }
        let span = high > low ? high - low : 1
        let step = rect.width / CGFloat(values.count - 1)
        var drawing = false
        for (index, value) in values.enumerated() {
            guard let value else {
                drawing = false
                continue
            }
            // Like the layout: 3 of 25 points room above and below the curve.
            let share = CGFloat((value - low) / span)
            let point = CGPoint(x: rect.minX + step * CGFloat(index),
                                y: rect.minY + rect.height * (22 - 19 * share) / 25)
            if drawing {
                path.addLine(to: point)
            } else {
                path.move(to: point)
            }
            drawing = true
        }
        return path
    }
}
