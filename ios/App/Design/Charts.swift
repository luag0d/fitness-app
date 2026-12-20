import Charts
import SwiftUI

/// One value of a trend; nil leaves a gap (no data that day or hour). The optional range
/// (lowest to highest value of the slot) is drawn behind the line or bar.
struct TrendPoint: Identifiable {
    let date: Date
    let value: Double?
    var range: ClosedRange<Double>? = nil
    var id: Date { date }
}

enum TrendAxis {
    case hours
    case days
}

/// Values over time like `chart()` of the layout: dashed grid lines with their values on the
/// right, a line (optionally with area) or bars. The newest value has the full colour, older
/// ones are muted, days without data stay gaps. Optional: the personal normal range as a band
/// and a goal as a dashed line, and per point a range from low to high as a thin bar behind the
/// line or bar. Tapping or dragging shows a vertical line, a dot and a label
/// such as "18. Dez. · 48 ms" or "Keine Daten"; VoiceOver steps through the values by swiping
/// up and down.
struct TrendChart: View {
    let points: [TrendPoint]
    let topic: Topic
    let mode: ChartMode
    var axis: TrendAxis = .days
    /// Unit in the selection label, e.g. "ms" or "/min"; empty for none.
    var unit = ""
    /// Decimal places of the values in the selection label.
    var digits = 0
    /// Fixed value range, e.g. 40...140 for the pulse; computed from the values if nil.
    var scale: ClosedRange<Double>? = nil
    var normalRange: ClosedRange<Double>? = nil
    var goal: Double? = nil
    /// Area under the line; only drawn as long as the line has no gap.
    var showsArea = false
    var height: CGFloat = 130
    let accessibilityText: String

    @State private var selection: Date?
    @Environment(\.palette) private var palette

    private struct Plotted: Identifiable {
        let date: Date
        let value: Double
        let range: ClosedRange<Double>?
        let isNewest: Bool
        /// Increases after every gap; each segment is its own line.
        let segment: Int
        /// No neighbour in the same segment, so the line alone would not show it.
        let isolated: Bool
        var id: Date { date }
    }

    var body: some View {
        let plotted = self.plotted
        let ticks = self.ticks(for: plotted.flatMap { point -> [Double] in
            [point.value] + (point.range.map { [$0.lowerBound, $0.upperBound] } ?? [])
        })
        let domain = (ticks.first ?? 0)...(ticks.last ?? 1)
        let drawsArea = showsArea && Set(plotted.map(\.segment)).count <= 1
        let selected = selectedIndex
        Chart {
            if let normalRange {
                RectangleMark(xStart: .value("Beginn", xDomain.lowerBound),
                              xEnd: .value("Ende", xDomain.upperBound),
                              yStart: .value("Untergrenze", normalRange.lowerBound),
                              yEnd: .value("Obergrenze", normalRange.upperBound))
                    .foregroundStyle(topic.color.opacity(0.1))
            }
            // Ranges first, so line and bars lie on top of them.
            ForEach(plotted) { point in
                if let range = point.range {
                    BarMark(x: .value("Zeit", point.date, unit: dateUnit),
                            yStart: .value("Tief", range.lowerBound),
                            yEnd: .value("Hoch", range.upperBound),
                            width: .ratio(mode == .bars ? 0.35 : 0.5))
                        .foregroundStyle(topic.color.opacity(0.35))
                        .cornerRadius(3)
                }
            }
            ForEach(plotted) { point in
                if mode == .bars {
                    BarMark(x: .value("Zeit", point.date, unit: dateUnit),
                            yStart: .value("Basis", domain.lowerBound),
                            yEnd: .value("Wert", point.value),
                            width: barWidth)
                        .foregroundStyle(point.isNewest ? topic.color : topic.muted)
                        .cornerRadius(points.count > 60 ? 1 : 4)
                } else {
                    if drawsArea {
                        AreaMark(x: .value("Zeit", point.date, unit: dateUnit),
                                 yStart: .value("Basis", domain.lowerBound),
                                 yEnd: .value("Wert", point.value))
                            .foregroundStyle(LinearGradient(colors: [topic.color.opacity(0.32), topic.color.opacity(0.01)],
                                                            startPoint: .top, endPoint: .bottom))
                            .interpolationMethod(interpolation)
                    }
                    LineMark(x: .value("Zeit", point.date, unit: dateUnit),
                             y: .value("Wert", point.value),
                             series: .value("Abschnitt", point.segment))
                        .foregroundStyle(topic.color)
                        .lineStyle(StrokeStyle(lineWidth: points.count > 30 ? 1.5 : 2.2, lineCap: .round, lineJoin: .round))
                        .interpolationMethod(interpolation)
                    if point.isNewest || point.isolated || points.count <= 7 {
                        PointMark(x: .value("Zeit", point.date, unit: dateUnit),
                                  y: .value("Wert", point.value))
                            .symbol {
                                Circle()
                                    .fill(topic.color)
                                    .frame(width: point.isNewest ? 9 : 6, height: point.isNewest ? 9 : 6)
                                    .overlay { Circle().stroke(palette.background, lineWidth: 2) }
                            }
                    }
                }
            }
            if let goal {
                RuleMark(y: .value("Ziel", goal))
                    .foregroundStyle(palette.text.opacity(0.85))
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 3]))
            }
            if let selected {
                let point = points[selected]
                RuleMark(x: .value("Auswahl", point.date, unit: dateUnit))
                    .foregroundStyle(palette.muted)
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .annotation(position: .top, spacing: 4,
                                overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                        Text(selectionLabel(selected))
                            .font(.legend.monospacedDigit())
                            .foregroundStyle(palette.background)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 6)
                            .background(palette.text, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                    }
                if let value = point.value {
                    PointMark(x: .value("Auswahl", point.date, unit: dateUnit),
                              y: .value("Wert", value))
                        .symbol {
                            Circle()
                                .fill(Color.white)
                                .frame(width: 8.6, height: 8.6)
                                .overlay { Circle().stroke(topic.color, lineWidth: 2) }
                        }
                }
            }
        }
        .chartXScale(domain: xDomain)
        .chartYScale(domain: domain)
        .chartYAxis {
            AxisMarks(position: .trailing, values: ticks) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                    .foregroundStyle(palette.rule)
                AxisValueLabel {
                    Text(Self.tickLabel(value.as(Double.self)))
                }
                .font(.axis)
                .foregroundStyle(palette.muted)
            }
        }
        .chartXAxis {
            AxisMarks(values: axisDates) { value in
                AxisValueLabel(format: labelFormat, anchor: labelAnchor(index: value.index, count: value.count))
                    .font(.axis)
                    .foregroundStyle(palette.muted)
            }
        }
        .chartXSelection(value: $selection)
        .frame(height: height)
        .padding(.top, 11)
        .accessibilityElement()
        .accessibilityLabel(accessibilityText)
        .accessibilityValue(accessibilityValue)
        .accessibilityAdjustableAction { direction in
            step(up: direction == .increment)
        }
    }

    /// Values without the gaps, numbered by segment: a nil between two values starts a
    /// new segment, so the line does not bridge days without data.
    private var plotted: [Plotted] {
        var entries: [(date: Date, value: Double, range: ClosedRange<Double>?, segment: Int)] = []
        var segment = 0
        var previousWasGap = false
        for point in points {
            guard let value = point.value else {
                previousWasGap = true
                continue
            }
            if previousWasGap && !entries.isEmpty { segment += 1 }
            previousWasGap = false
            entries.append((point.date, value, point.range, segment))
        }
        let sizes = Dictionary(grouping: entries, by: \.segment).mapValues(\.count)
        return entries.enumerated().map { index, entry in
            Plotted(date: entry.date, value: entry.value, range: entry.range, isNewest: index == entries.count - 1,
                    segment: entry.segment, isolated: sizes[entry.segment] == 1)
        }
    }

    /// Grid lines from low to high in round steps; bars start at zero. A fixed scale gets
    /// its bounds and middle.
    private func ticks(for values: [Double]) -> [Double] {
        if let scale {
            // A value outside the fixed scale widens it in steps of a fifth of the scale, so
            // no line or bar is drawn past the plot.
            let step = (scale.upperBound - scale.lowerBound) / 5
            let low = min(scale.lowerBound, ((values.min() ?? scale.lowerBound) / step).rounded(.down) * step)
            let high = max(scale.upperBound, ((values.max() ?? scale.upperBound) / step).rounded(.up) * step)
            return [low, (low + high) / 2, high]
        }
        var all = values
        if let normalRange { all += [normalRange.lowerBound, normalRange.upperBound] }
        if let goal { all.append(goal) }
        guard var low = all.min(), var high = all.max() else { return [0, 1] }
        if mode == .bars { low = min(0, low) }
        let step = Self.roundStep((high - low) / 2)
        low = (low / step).rounded(.down) * step
        high = (high / step).rounded(.up) * step
        if high <= low { high = low + step }
        return Array(stride(from: low, through: high + step / 2, by: step))
    }

    /// 1, 2, 2.5 or 5 times a power of ten, at least the given step.
    private static func roundStep(_ raw: Double) -> Double {
        guard raw > 0, raw.isFinite else { return 1 }
        let power = pow(10, log10(raw).rounded(.down))
        for factor in [1, 2, 2.5, 5] where factor * power >= raw {
            return factor * power
        }
        return 10 * power
    }

    private static func tickLabel(_ value: Double?) -> String {
        value.map { DisplayFormat.number($0, digits: 1) } ?? ""
    }

    private var dateUnit: Calendar.Component { axis == .hours ? .hour : .day }

    private var interpolation: InterpolationMethod { points.count > 30 ? .linear : .monotone }

    /// At most 23 pt wide like the layout; with many values a share of the slot.
    private var barWidth: MarkDimension { points.count <= 7 ? .fixed(23) : .ratio(0.7) }

    /// The whole period, also the days or hours still to come.
    private var xDomain: ClosedRange<Date> {
        guard let first = points.first?.date, let last = points.last?.date else {
            let now = Date()
            return now...now.addingTimeInterval(1)
        }
        let end = Calendar.current.date(byAdding: dateUnit, value: 1, to: last) ?? last
        return first...max(end, first.addingTimeInterval(1))
    }

    /// Days: labels in the middle of the day, every day up to 7, otherwise five spread over
    /// the period. Hours: labels at the full hour, every hour up to 7, otherwise every sixth.
    private var axisDates: [Date] {
        let count = points.count
        guard count > 0 else { return [] }
        if axis == .hours {
            return stride(from: 0, to: count, by: count <= 7 ? 1 : 6).map { points[$0].date }
        }
        let indices = count <= 7
            ? Array(0..<count)
            : Array(Set((0..<5).map { Int((Double(count - 1) * Double($0) / 4).rounded()) })).sorted()
        return indices.map { points[$0].date.addingTimeInterval(12 * 60 * 60) }
    }

    /// Weekdays for a week, otherwise the date; times for hours.
    private var labelFormat: Date.FormatStyle {
        if axis == .hours { return .dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits) }
        if points.count <= 7 { return .dateTime.weekday(.abbreviated) }
        return .dateTime.day(.twoDigits).month(.twoDigits)
    }

    /// Like the layout: with many values the first and last label of a line sit inside the plot.
    /// A week has room around its seven points, so its labels stay centred under them. The
    /// last label of the hours (18:00) is not at the edge and stays centred too.
    private func labelAnchor(index: Int, count: Int) -> UnitPoint {
        guard mode == .line, count > 1, points.count > 7 else { return .top }
        if index == 0 { return .topLeading }
        if index == count - 1, axis != .hours { return .topTrailing }
        return .top
    }

    /// The point under the finger or chosen with VoiceOver.
    private var selectedIndex: Int? {
        guard let selection, !points.isEmpty else { return nil }
        return points.lastIndex { $0.date <= selection } ?? 0
    }

    /// "14:00 · 89 /min · 70–128"; spoken with "von … bis …" for the range.
    private func selectionLabel(_ index: Int, spoken: Bool = false) -> String {
        let point = points[index]
        let when = axis == .hours
            ? point.date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
            : point.date.formatted(.dateTime.day().month(.abbreviated))
        guard let value = point.value else { return "\(when) · Keine Daten" }
        let number = DisplayFormat.number(value, digits: digits)
        let label = unit.isEmpty ? "\(when) · \(number)" : "\(when) · \(number) \(unit)"
        guard let range = point.range, range.lowerBound < range.upperBound else { return label }
        let low = DisplayFormat.number(range.lowerBound, digits: digits)
        let high = DisplayFormat.number(range.upperBound, digits: digits)
        return spoken ? "\(label), von \(low) bis \(high)" : "\(label) · \(low)–\(high)"
    }

    private var accessibilityValue: String {
        guard !points.isEmpty else { return "Keine Daten" }
        let newest = points.lastIndex { $0.value != nil } ?? points.count - 1
        return selectionLabel(selectedIndex ?? newest, spoken: true)
    }

    private func step(up: Bool) {
        guard !points.isEmpty else { return }
        let current = selectedIndex ?? (points.lastIndex { $0.value != nil } ?? points.count - 1)
        let next = up ? min(current + 1, points.count - 1) : max(current - 1, 0)
        selection = points[next].date
    }
}

/// A value against the personal normal range (.range): band for the range, knob for the value.
struct RangeBar: View {
    let value: Double
    let normal: ClosedRange<Double>
    /// Shown part of the scale; values outside sit at the edge.
    let scale: ClosedRange<Double>
    let topic: Topic
    let accessibilityText: String

    @Environment(\.palette) private var palette

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            Rectangle()
                .fill(palette.rule)
                .overlay(alignment: .leading) {
                    Rectangle()
                        .fill(topic.color.opacity(0.68))
                        .frame(width: max(position(normal.upperBound) - position(normal.lowerBound), 0) * width)
                        .offset(x: position(normal.lowerBound) * width)
                }
                .overlay(alignment: .leading) {
                    ZStack {
                        Circle().fill(palette.background).frame(width: 17, height: 17)
                        Circle().fill(palette.text).frame(width: 13, height: 13)
                    }
                    .offset(x: position(value) * width - 8.5)
                }
        }
        .frame(height: 7)
        .padding(.top, 18)
        .padding(.bottom, 10)
        .accessibilityElement()
        .accessibilityLabel(accessibilityText)
    }

    private func position(_ number: Double) -> CGFloat {
        let span = scale.upperBound - scale.lowerBound
        guard span > 0 else { return 0 }
        return CGFloat(min(max((number - scale.lowerBound) / span, 0), 1))
    }
}

/// One part of a night: asleep or awake.
struct SleepSegment {
    let minutes: Int
    let asleep: Bool
}

/// The night like `sleep()` of the layout: sleep below in sky, awake above in amber, a seam
/// at every change, times below and a legend.
struct SleepTimeline: View {
    let segments: [SleepSegment]
    let labels: [String]
    let accessibilityText: String

    /// Seam between two parts (#c9bcff77).
    private static let seam = Color(hex: 0xC9BCFF, opacity: 0x77 / 255.0)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            GeometryReader { proxy in
                let total = CGFloat(max(segments.reduce(0) { $0 + $1.minutes }, 1))
                let perMinute = proxy.size.width / total
                // Drawn on 76 units of height like the layout.
                let unit = proxy.size.height / 76
                ZStack(alignment: .topLeading) {
                    ForEach(Array(placed.enumerated()), id: \.offset) { index, part in
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(part.segment.asleep ? Theme.sky : Theme.amber)
                            .frame(width: max(CGFloat(part.segment.minutes) * perMinute, 1), height: 31 * unit)
                            .offset(x: CGFloat(part.start) * perMinute, y: (part.segment.asleep ? 38 : 3) * unit)
                        if index > 0 {
                            Rectangle()
                                .fill(Self.seam)
                                .frame(width: 2.5, height: 34 * unit)
                                .offset(x: CGFloat(part.start) * perMinute - 1.25, y: 20 * unit)
                        }
                    }
                }
            }
            .frame(height: 56)
            .padding(.top, 14)
            .accessibilityElement()
            .accessibilityLabel(accessibilityText)
            AxisLabels(labels: labels)
            Legend(items: [(Theme.sky, "Schlaf"), (Theme.amber, "Wach")])
                .padding(.top, 12)
        }
    }

    /// Every part with its start in minutes after the first.
    private var placed: [(start: Int, segment: SleepSegment)] {
        var result: [(start: Int, segment: SleepSegment)] = []
        var start = 0
        for segment in segments {
            result.append((start, segment))
            start += segment.minutes
        }
        return result
    }
}

/// Times of falling asleep and waking up over several nights.
struct SleepWindow: Identifiable {
    let label: String
    /// Hours after 22:00, may be negative for earlier.
    let start: Double
    let end: Double
    var id: String { label }
}

/// Sleep windows of several nights like "Regelmäßigkeit" of the layout: one bar per night
/// from falling asleep (top) to waking up (bottom), 22:00 to 10:00, the last night in full
/// colour.
struct SleepWindowChart: View {
    let nights: [SleepWindow]
    let accessibilityText: String

    @Environment(\.palette) private var palette

    var body: some View {
        Chart {
            ForEach(Array(nights.enumerated()), id: \.offset) { index, night in
                // Negative values, so the night runs downwards like in the layout.
                BarMark(x: .value("Nacht", night.label),
                        yStart: .value("Einschlafen", -Self.clamped(night.start)),
                        yEnd: .value("Aufwachen", -Self.clamped(night.end)),
                        width: .fixed(20))
                    .foregroundStyle(Theme.sky.opacity(index == nights.count - 1 ? 1 : 0.5))
                    .cornerRadius(7)
            }
        }
        .chartYScale(domain: -12.0...0.0)
        .chartYAxis {
            AxisMarks(position: .trailing, values: [0.0, -4, -8, -12]) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                    .foregroundStyle(palette.rule)
                AxisValueLabel {
                    Text(Self.clockLabel(value.as(Double.self)))
                }
                .font(.axis)
                .foregroundStyle(palette.muted)
            }
        }
        .chartXAxis {
            AxisMarks { _ in
                AxisValueLabel()
                    .font(.legend)
                    .foregroundStyle(palette.muted)
            }
        }
        .frame(height: 150)
        .padding(.top, 14)
        .accessibilityElement()
        .accessibilityLabel(accessibilityText)
    }

    private static func clamped(_ hours: Double) -> Double {
        min(max(hours, 0), 12)
    }

    /// Axis value (negative hours after 22:00) as clock time.
    private static func clockLabel(_ value: Double?) -> String {
        guard let value else { return "" }
        let hour = (22 + Int((-value).rounded())) % 24
        return hour < 10 ? "0\(hour):00" : "\(hour):00"
    }
}

/// How active the body is at rest, one cell per half hour.
enum ActivationLevel {
    case normal
    case raised
    case high
    /// Not rated: the band notices movement.
    case moving
    /// Not rated: recovery after training.
    case afterTraining

    var color: Color {
        switch self {
        case .normal: Theme.sky
        case .raised: Theme.amber
        case .high: Theme.ember
        case .moving: Theme.slate
        case .afterTraining: Theme.blue
        }
    }
}

/// Activation at rest like `today()` of the layout: one cell per half hour, times below,
/// legend.
struct ActivationStrip: View {
    let cells: [ActivationLevel]
    let labels: [String]
    let accessibilityText: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 3) {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, level in
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(level.color)
                }
            }
            .frame(height: 29)
            .padding(.top, 18)
            .accessibilityElement()
            .accessibilityLabel(accessibilityText)
            AxisLabels(labels: labels)
            // Two rows, so the legend fits on a small iPhone too.
            VStack(alignment: .leading, spacing: 6) {
                Legend(items: [(ActivationLevel.normal.color, "Normal"),
                               (ActivationLevel.raised.color, "Erhöht"),
                               (ActivationLevel.high.color, "stark erhöht")])
                Legend(items: [(ActivationLevel.moving.color, "Bewegung"),
                               (ActivationLevel.afterTraining.color, "Nach dem Training")])
            }
            .padding(.top, 12)
        }
    }
}

/// Coloured dots with words below a chart (.legend).
struct Legend: View {
    let items: [(color: Color, text: String)]

    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 10) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                HStack(spacing: 5) {
                    Circle()
                        .fill(item.color)
                        .frame(width: 8, height: 8)
                        .accessibilityHidden(true)
                    Text(item.text)
                }
            }
        }
        .font(.legend)
        .foregroundStyle(palette.muted)
    }
}

/// Labels spread evenly under a strip (.axis).
struct AxisLabels: View {
    let labels: [String]

    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(labels.enumerated()), id: \.offset) { index, label in
                Text(label)
                if index < labels.count - 1 { Spacer(minLength: 4) }
            }
        }
        .font(.axis)
        .foregroundStyle(palette.muted)
        .padding(.top, 6)
        .accessibilityHidden(true)
    }
}
