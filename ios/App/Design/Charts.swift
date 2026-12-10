import Charts
import SwiftUI

/// One value of a trend; nil leaves a gap (no data that day or hour).
struct TrendPoint: Identifiable {
    let date: Date
    let value: Double?
    var id: Date { date }
}

enum TrendAxis {
    case hours
    case days
}

/// Values over time as bars or as a line with area. The newest value has the full
/// colour, older ones are muted. Optional: the personal normal range as a band and a
/// goal as dashed line.
struct TrendChart: View {
    let points: [TrendPoint]
    let topic: Topic
    let mode: ChartMode
    var axis: TrendAxis = .days
    var normalRange: ClosedRange<Double>?
    var goal: Double?
    var height: CGFloat = 120
    let accessibilityText: String

    private struct Plotted: Identifiable {
        let date: Date
        let value: Double
        let isNewest: Bool
        /// Increases after every gap; each segment is its own line.
        let segment: Int
        /// No neighbour in the same segment, so the line alone would not show it.
        let isolated: Bool
        var id: Date { date }
    }

    var body: some View {
        let plotted = self.plotted
        let domain = yDomain(plotted)
        // The area cannot be split into segments, so it is only drawn without gaps. With a
        // normal range the band is the area, a second one under the line would hide it.
        let showsArea = Set(plotted.map(\.segment)).count <= 1 && normalRange == nil
        Chart {
            if let normalRange, let first = points.first?.date, let last = points.last?.date {
                RectangleMark(xStart: .value("Beginn", first, unit: unit),
                              xEnd: .value("Ende", last, unit: unit),
                              yStart: .value("Untergrenze", normalRange.lowerBound),
                              yEnd: .value("Obergrenze", normalRange.upperBound))
                    .foregroundStyle(topic.color.opacity(0.12))
            }
            ForEach(plotted) { point in
                if mode == .bars {
                    BarMark(x: .value("Zeit", point.date, unit: unit),
                            yStart: .value("Basis", domain.lowerBound),
                            yEnd: .value("Wert", point.value))
                        .foregroundStyle(point.isNewest ? topic.color : topic.muted)
                        .cornerRadius(4)
                } else {
                    if showsArea {
                        AreaMark(x: .value("Zeit", point.date, unit: unit),
                                 yStart: .value("Basis", domain.lowerBound),
                                 yEnd: .value("Wert", point.value))
                            .foregroundStyle(topic.color.opacity(0.14))
                            .interpolationMethod(.monotone)
                    }
                    LineMark(x: .value("Zeit", point.date, unit: unit),
                             y: .value("Wert", point.value),
                             series: .value("Abschnitt", point.segment))
                        .foregroundStyle(topic.color)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                        .interpolationMethod(.monotone)
                    if point.isolated && !point.isNewest {
                        PointMark(x: .value("Zeit", point.date, unit: unit),
                                  y: .value("Wert", point.value))
                            .foregroundStyle(topic.color)
                            .symbolSize(30)
                    }
                    if point.isNewest {
                        PointMark(x: .value("Zeit", point.date, unit: unit),
                                  y: .value("Wert", point.value))
                            .foregroundStyle(topic.color)
                            .symbolSize(70)
                    }
                }
            }
            if let goal {
                RuleMark(y: .value("Ziel", goal))
                    .foregroundStyle(Theme.secondary)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
            }
        }
        .chartXScale(domain: xDomain)
        .chartYScale(domain: domain)
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks(values: .stride(by: strideComponent, count: strideCount)) { _ in
                AxisValueLabel(format: labelFormat)
                    .font(.axis)
                    .foregroundStyle(Theme.secondary)
            }
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityLabel(accessibilityText)
    }

    /// Values without the gaps, numbered by segment: a nil between two values starts a
    /// new segment, so the line does not bridge days without data.
    private var plotted: [Plotted] {
        var entries: [(date: Date, value: Double, segment: Int)] = []
        var segment = 0
        var previousWasGap = false
        for point in points {
            guard let value = point.value else {
                previousWasGap = true
                continue
            }
            if previousWasGap && !entries.isEmpty { segment += 1 }
            previousWasGap = false
            entries.append((point.date, value, segment))
        }
        let sizes = Dictionary(grouping: entries, by: \.segment).mapValues(\.count)
        return entries.enumerated().map { index, entry in
            Plotted(date: entry.date, value: entry.value, isNewest: index == entries.count - 1,
                    segment: entry.segment, isolated: sizes[entry.segment] == 1)
        }
    }

    /// Bars start at zero; a line gets some room below its lowest value, so changes
    /// stay visible.
    private func yDomain(_ plotted: [Plotted]) -> ClosedRange<Double> {
        var values = plotted.map(\.value)
        if let normalRange { values += [normalRange.lowerBound, normalRange.upperBound] }
        if let goal { values.append(goal) }
        guard let low = values.min(), let high = values.max() else { return 0...1 }
        let span = max(high - low, 1)
        let lower = mode == .bars ? min(0, low) : low - span * 0.25
        return lower...(high + span * 0.08)
    }

    private var unit: Calendar.Component { axis == .hours ? .hour : .day }

    /// The whole period, also the days or hours still to come.
    private var xDomain: ClosedRange<Date> {
        guard let first = points.first?.date, let last = points.last?.date else {
            let now = Date()
            return now...now.addingTimeInterval(1)
        }
        let end = Calendar.current.date(byAdding: unit, value: 1, to: last) ?? last
        return first...max(end, first.addingTimeInterval(1))
    }

    private var strideComponent: Calendar.Component {
        switch axis {
        case .hours: .hour
        case .days: points.count > 31 ? .month : .day
        }
    }

    private var strideCount: Int {
        switch axis {
        case .hours: 6
        case .days: points.count > 31 ? 1 : (points.count > 7 ? 7 : 1)
        }
    }

    private var labelFormat: Date.FormatStyle {
        if axis == .hours { return .dateTime.hour(.defaultDigits(amPM: .omitted)) }
        if points.count > 31 { return .dateTime.month(.abbreviated) }
        if points.count > 7 { return .dateTime.day().month(.defaultDigits) }
        return .dateTime.weekday(.abbreviated)
    }
}

/// A value against the personal normal range: track, band for the range, dot for the
/// value.
struct RangeBar: View {
    let value: Double
    let normal: ClosedRange<Double>
    /// Shown part of the scale; values outside sit at the edge.
    let scale: ClosedRange<Double>
    let topic: Topic
    let accessibilityText: String

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.raised)
                Capsule()
                    .fill(topic.muted)
                    .frame(width: max(position(normal.upperBound) - position(normal.lowerBound), 0) * width)
                    .offset(x: position(normal.lowerBound) * width)
                Circle()
                    .fill(topic.color)
                    .overlay(Circle().stroke(Theme.card, lineWidth: 3))
                    .frame(width: 14, height: 14)
                    .offset(x: position(value) * width - 7)
            }
        }
        .frame(height: 6)
        .padding(.vertical, 4)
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

/// The night as a strip: high blocks asleep, low blocks awake.
struct SleepTimeline: View {
    let segments: [SleepSegment]
    let labels: [String]
    let accessibilityText: String

    private let gap: CGFloat = 3

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            GeometryReader { proxy in
                let total = max(segments.reduce(0) { $0 + $1.minutes }, 1)
                let available = proxy.size.width - gap * CGFloat(max(segments.count - 1, 0))
                HStack(alignment: .center, spacing: gap) {
                    ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                        RoundedRectangle(cornerRadius: segment.asleep ? 8 : 6, style: .continuous)
                            .fill(segment.asleep ? Theme.lavender : Theme.lavender.opacity(0.3))
                            .frame(width: available * CGFloat(segment.minutes) / CGFloat(total),
                                   height: segment.asleep ? 38 : 14)
                    }
                }
                .frame(height: 38)
            }
            .frame(height: 38)
            .accessibilityElement()
            .accessibilityLabel(accessibilityText)
            AxisLabels(labels: labels)
            HStack(spacing: 14) {
                LegendItem(text: "Schlaf") { swatch(Theme.lavender) }
                LegendItem(text: "wach") { swatch(Theme.lavender.opacity(0.3)) }
            }
        }
    }

    private func swatch(_ color: Color) -> some View {
        RoundedRectangle(cornerRadius: 3).fill(color)
    }
}

/// Times of falling asleep and waking up over several nights, for the regularity.
struct SleepWindow: Identifiable {
    let label: String
    /// Hours after 22:00, may be negative for earlier.
    let start: Double
    let end: Double
    var id: String { label }
}

struct SleepWindowChart: View {
    let nights: [SleepWindow]
    let accessibilityText: String

    var body: some View {
        Chart {
            ForEach(Array(nights.enumerated()), id: \.offset) { index, night in
                BarMark(xStart: .value("Einschlafen", night.start),
                        xEnd: .value("Aufwachen", night.end),
                        y: .value("Nacht", night.label),
                        height: .fixed(12))
                    .foregroundStyle(index == nights.count - 1 ? Theme.lavender : Theme.lavender.opacity(0.45))
                    .cornerRadius(6)
            }
        }
        .chartXScale(domain: 0...11)
        .chartXAxis {
            AxisMarks(values: [0.0, 2, 5, 8, 11]) { value in
                AxisValueLabel {
                    Text(Self.clockLabel(value.as(Double.self)))
                }
                .font(.axis)
                .foregroundStyle(Theme.secondary)
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading) { _ in
                AxisValueLabel()
                    .font(.axis)
                    .foregroundStyle(Theme.secondary)
            }
        }
        .frame(height: CGFloat(nights.count) * 19 + 24)
        .accessibilityElement()
        .accessibilityLabel(accessibilityText)
    }

    /// Hours after 22:00 as clock hour.
    private static func clockLabel(_ hours: Double?) -> String {
        guard let hours else { return "" }
        return "\((22 + Int(hours)) % 24)"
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
}

struct ActivationStrip: View {
    let cells: [ActivationLevel]
    let labels: [String]
    let accessibilityText: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 3) {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, level in
                    ActivationCell(level: level)
                        .frame(maxWidth: .infinity)
                        .frame(height: 30)
                }
            }
            .accessibilityElement()
            .accessibilityLabel(accessibilityText)
            AxisLabels(labels: labels)
            FlowLegend()
        }
    }
}

private struct ActivationCell: View {
    let level: ActivationLevel

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
        switch level {
        case .normal: shape.fill(Color(hex: 0x2A3140))
        case .raised: shape.fill(Theme.amber)
        case .high: shape.fill(Theme.coral)
        case .moving: shape.stroke(Theme.separator, lineWidth: 1)
        case .afterTraining:
            Hatch()
                .stroke(Color(hex: 0x3A4152), lineWidth: 2)
                .clipShape(shape)
        }
    }
}

private struct FlowLegend: View {
    var body: some View {
        // Two rows, so it fits next to each other on a small iPhone too.
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 14) {
                LegendItem(text: "normal") { ActivationCell(level: .normal) }
                LegendItem(text: "erhöht") { ActivationCell(level: .raised) }
                LegendItem(text: "stark erhöht") { ActivationCell(level: .high) }
            }
            HStack(spacing: 14) {
                LegendItem(text: "in Bewegung") { ActivationCell(level: .moving) }
                LegendItem(text: "nach Training") { ActivationCell(level: .afterTraining) }
            }
        }
    }
}

/// Diagonal lines for "nach Training".
private struct Hatch: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        var x = -rect.height
        while x < rect.width {
            path.move(to: CGPoint(x: x, y: rect.maxY))
            path.addLine(to: CGPoint(x: x + rect.height, y: rect.minY))
            x += 6
        }
        return path
    }
}

/// Small coloured square and a word.
struct LegendItem<Swatch: View>: View {
    let text: String
    @ViewBuilder var swatch: Swatch

    var body: some View {
        HStack(spacing: 6) {
            swatch.frame(width: 10, height: 10)
            Text(text)
                .font(.axis)
                .foregroundStyle(Theme.secondary)
        }
    }
}

/// Labels spread evenly under a strip.
struct AxisLabels: View {
    let labels: [String]

    var body: some View {
        HStack {
            ForEach(Array(labels.enumerated()), id: \.offset) { index, label in
                Text(label)
                if index < labels.count - 1 { Spacer(minLength: 0) }
            }
        }
        .font(.axis)
        .foregroundStyle(Theme.secondary)
        .accessibilityHidden(true)
    }
}
