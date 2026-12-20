import Foundation

/// Heart rate of one second, derived from a historical record (heart rate above 0).
public struct HeartSample: Equatable, Sendable {
    public let unix: UInt32
    public let heartRate: UInt8

    public init(unix: UInt32, heartRate: UInt8) {
        self.unix = unix
        self.heartRate = heartRate
    }
}

/// Median heart rate of one minute.
public struct HeartMinute: Equatable, Sendable {
    public let start: Date
    public let median: Double
    public let samples: Int
}

/// Mean, lowest and highest minute value of one hour; all nil without minute values.
public struct HeartHour: Equatable, Sendable {
    public let start: Date
    public let mean: Double?
    public let low: Double?
    public let high: Double?
}

public struct HeartDaySummary: Equatable, Sendable {
    /// Every hour of the day, also the ones still to come (nil).
    public let hours: [HeartHour]
    public let low: Double?
    public let mean: Double?
    public let high: Double?
    public let latest: HeartMinute?
    public let minutes: Int

    /// The latest minute value counts as "now" if it is at most `HeartDay.currentWindow` old.
    public func isCurrent(at now: Date) -> Bool {
        guard let latest else { return false }
        return now.timeIntervalSince(latest.start) <= HeartDay.currentWindow
    }
}

/// "Puls heute" after docs/berechnungsgrundlagen.md: seconds are never rated on their own
/// (section 2.2), everything builds on minute medians.
public enum HeartDay {
    /// A minute counts only with at least this many seconds of data (own choice).
    public static let minimumSamplesPerMinute = 20
    /// How old the latest minute may be to be shown as the current heart rate.
    public static let currentWindow: TimeInterval = 15 * 60

    /// Minute medians in time order, only minutes with enough seconds.
    public static func minutes(_ samples: [HeartSample]) -> [HeartMinute] {
        var byMinute: [UInt32: [UInt8]] = [:]
        for sample in samples {
            byMinute[sample.unix / 60 * 60, default: []].append(sample.heartRate)
        }
        return byMinute.keys.sorted().compactMap { minute in
            let values = byMinute[minute]!
            guard values.count >= minimumSamplesPerMinute else { return nil }
            return HeartMinute(start: Date(timeIntervalSince1970: TimeInterval(minute)),
                               median: median(values), samples: values.count)
        }
    }

    /// Summary of the day that starts at `dayStart` in `calendar`. Samples outside the
    /// day are ignored.
    public static func summary(samples: [HeartSample], dayStart: Date, calendar: Calendar) -> HeartDaySummary {
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart.addingTimeInterval(86_400)
        let inDay = samples.filter {
            let date = Date(timeIntervalSince1970: TimeInterval($0.unix))
            return date >= dayStart && date < dayEnd
        }
        let minuteValues = minutes(inDay)

        var hourStarts: [Date] = []
        var hour = dayStart
        while hour < dayEnd {
            hourStarts.append(hour)
            guard let next = calendar.date(byAdding: .hour, value: 1, to: hour), next > hour else { break }
            hour = next
        }
        var sums = [Double](repeating: 0, count: hourStarts.count)
        var counts = [Int](repeating: 0, count: hourStarts.count)
        var lows = [Double?](repeating: nil, count: hourStarts.count)
        var highs = [Double?](repeating: nil, count: hourStarts.count)
        var index = 0
        for minute in minuteValues {
            while index + 1 < hourStarts.count && hourStarts[index + 1] <= minute.start { index += 1 }
            sums[index] += minute.median
            counts[index] += 1
            lows[index] = min(lows[index] ?? minute.median, minute.median)
            highs[index] = max(highs[index] ?? minute.median, minute.median)
        }
        let hours = hourStarts.enumerated().map { offset, start in
            HeartHour(start: start, mean: counts[offset] > 0 ? sums[offset] / Double(counts[offset]) : nil,
                      low: lows[offset], high: highs[offset])
        }

        let medians = minuteValues.map(\.median)
        return HeartDaySummary(
            hours: hours,
            low: medians.min(),
            mean: medians.isEmpty ? nil : medians.reduce(0, +) / Double(medians.count),
            high: medians.max(),
            latest: minuteValues.last,
            minutes: minuteValues.count
        )
    }

    static func median(_ values: [UInt8]) -> Double {
        let sorted = values.sorted()
        let middle = sorted.count / 2
        if sorted.count % 2 == 1 { return Double(sorted[middle]) }
        return (Double(sorted[middle - 1]) + Double(sorted[middle])) / 2
    }
}
