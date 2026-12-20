import Foundation

/// Sleep window from the heart rate alone, the cross-check for the window from the arm angle
/// (Perez-Pozuelo 2022, docs/berechnungsgrundlagen.md 4.2 "Gegenprobe über den Puls").
/// Epochs are the minute values from `HeartDay.minutes`. Missing minutes are never sleep.
public enum PulseSleepWindow {
    /// The day runs from this hour of the previous day to this hour of the waking day.
    public static let dayStartHour = 15
    /// With fewer minute values in the day there is no window (own choice).
    public static let minimumMinutes = 12 * 60
    /// Sleep is a smoothed heart rate below this quantile of the day's minute values.
    public static let sleepQuantile = 0.325
    /// Width of the rolling median on the heart rate.
    public static let medianMinutes = 5
    public static let minimumBlockMinutes = 20
    public static let maximumGapMinutes = 90
    /// A block joins the window only with at most `maximumWakeMinutes` of wake in the
    /// `lookbackMinutes` before it (see `provisionalWindow`).
    public static let lookbackMinutes = 240
    public static let maximumWakeMinutes = 90
    /// Rolling standard deviation for the edges and its threshold in beats per minute.
    public static let spreadMinutes = 10
    public static let spreadThreshold = 6.0
    /// Search range for the edges: outside the window (before onset, after wake) and inside.
    public static let searchOutsideMinutes = 240
    public static let searchInsideMinutes = 60

    /// Sleep window of the night before `morning`, the start of the waking day in `calendar`.
    /// The day runs from 15:00 of the previous day to 15:00 in local time, so it has 23 or
    /// 25 hours when the clocks change. nil with fewer than `minimumMinutes` minute values
    /// or without a sleep block.
    public static func detect(minutes: [HeartMinute], morning: Date, calendar: Calendar) -> DateInterval? {
        let today = calendar.startOfDay(for: morning)
        guard let previous = calendar.date(byAdding: .day, value: -1, to: today),
              let start = calendar.date(bySettingHour: dayStartHour, minute: 0, second: 0, of: previous),
              let end = calendar.date(bySettingHour: dayStartHour, minute: 0, second: 0, of: today),
              end > start else { return nil }

        var pulse = [Double?](repeating: nil, count: Int(end.timeIntervalSince(start) / 60))
        for minute in minutes {
            let offset = minute.start.timeIntervalSince(start)
            guard offset >= 0 else { continue }
            let index = Int(offset / 60)
            if index < pulse.count { pulse[index] = minute.median }
        }
        let values = pulse.compactMap { $0 }
        guard values.count >= minimumMinutes else { return nil }

        // Interpretation: the rolling median smooths the heart rate before it is compared with
        // the threshold. The threshold comes from the unsmoothed minute values, the day's own
        // distribution. "Below" is strict.
        let threshold = quantile(sleepQuantile, of: values)
        let asleep = pulse.indices.map { index in
            pulse[index] != nil && median(around(index, in: pulse, width: medianMinutes)) < threshold
        }
        guard let window = provisionalWindow(asleep) else { return nil }
        let edges = refine(window, pulse: pulse)
        return DateInterval(start: start.addingTimeInterval(TimeInterval(edges.lowerBound * 60)),
                            end: start.addingTimeInterval(TimeInterval(edges.upperBound * 60)))
    }

    /// Blocks of at least `minimumBlockMinutes`, joined across gaps of up to
    /// `maximumGapMinutes`. The longest window wins, the earliest one on a tie.
    ///
    /// Interpretation of "blocks with more than 90 min of wake in the 4 hours before do not
    /// count": taken literally it would drop every night, because the evening before is awake.
    /// The rule therefore limits the bridging. A block joins the preceding window only if the
    /// 4 hours before it, counted from the start of that window, hold at most 90 min of wake.
    /// Otherwise it starts a window of its own. Wake is every minute outside the kept blocks.
    private static func provisionalWindow(_ asleep: [Bool]) -> Range<Int>? {
        let blocks = runs(asleep).filter { $0.count >= minimumBlockMinutes }
        var kept = [Bool](repeating: false, count: asleep.count)
        for block in blocks {
            for index in block { kept[index] = true }
        }
        var wakeBefore = [Int](repeating: 0, count: asleep.count + 1)
        for index in kept.indices {
            wakeBefore[index + 1] = wakeBefore[index] + (kept[index] ? 0 : 1)
        }

        var windows: [Range<Int>] = []
        for block in blocks {
            if let current = windows.last {
                let lookFrom = max(current.lowerBound, block.lowerBound - lookbackMinutes)
                let wake = wakeBefore[block.lowerBound] - wakeBefore[lookFrom]
                if block.lowerBound - current.upperBound <= maximumGapMinutes && wake <= maximumWakeMinutes {
                    windows[windows.count - 1] = current.lowerBound..<block.upperBound
                    continue
                }
            }
            windows.append(block)
        }
        return windows.max { $0.count < $1.count }
    }

    /// Sharpens the edges with the rolling standard deviation of the heart rate. Sleep starts
    /// after the last restless epoch from 240 min before to 60 min after the provisional onset
    /// and ends at the first restless epoch from 60 min before to 240 min after the provisional
    /// end. Without a restless epoch the provisional edge stays.
    ///
    /// Interpretation: the source names the search range only for the onset, for the end it is
    /// mirrored. The 10 minutes are centred on the epoch (5 before, 4 after) and use the
    /// unsmoothed minute values. Own choices: the deviation needs at least half of the minutes
    /// with data, and if the sharpened edges cross, the provisional window stays.
    private static func refine(_ window: Range<Int>, pulse: [Double?]) -> Range<Int> {
        let restless = pulse.indices.map { index in
            let values = around(index, in: pulse, width: spreadMinutes)
            return values.count >= spreadMinutes / 2 && standardDeviation(values) >= spreadThreshold
        }
        let onsetSearch = max(0, window.lowerBound - searchOutsideMinutes)
            ..< min(pulse.count, window.lowerBound + searchInsideMinutes)
        let wakeSearch = max(0, window.upperBound - searchInsideMinutes)
            ..< min(pulse.count, window.upperBound + searchOutsideMinutes)
        let onset = onsetSearch.last { restless[$0] }.map { $0 + 1 } ?? window.lowerBound
        let wake = wakeSearch.first { restless[$0] } ?? window.upperBound
        return onset < wake ? onset..<wake : window
    }

    /// Ranges of consecutive `true` values.
    private static func runs(_ flags: [Bool]) -> [Range<Int>] {
        var result: [Range<Int>] = []
        var start: Int?
        for (index, flag) in flags.enumerated() {
            if flag, start == nil { start = index }
            if !flag, let begin = start {
                result.append(begin..<index)
                start = nil
            }
        }
        if let begin = start { result.append(begin..<flags.count) }
        return result
    }

    /// Minute values present in `width` minutes centred on `index`, one more before for an even width.
    private static func around(_ index: Int, in pulse: [Double?], width: Int) -> [Double] {
        let lower = max(0, index - width / 2)
        let upper = min(pulse.count, index - width / 2 + width)
        return pulse[lower..<upper].compactMap { $0 }
    }

    /// Quantile with linear interpolation between neighbouring values.
    private static func quantile(_ q: Double, of values: [Double]) -> Double {
        let sorted = values.sorted()
        let position = q * Double(sorted.count - 1)
        let lower = Int(position)
        guard lower + 1 < sorted.count else { return sorted[lower] }
        return sorted[lower] + (position - Double(lower)) * (sorted[lower + 1] - sorted[lower])
    }

    private static func median(_ values: [Double]) -> Double {
        let sorted = values.sorted()
        let middle = sorted.count / 2
        if sorted.count % 2 == 1 { return sorted[middle] }
        return (sorted[middle - 1] + sorted[middle]) / 2
    }

    /// Sample standard deviation (n − 1).
    private static func standardDeviation(_ values: [Double]) -> Double {
        let mean = values.reduce(0, +) / Double(values.count)
        let squares = values.reduce(0) { $0 + ($1 - mean) * ($1 - mean) }
        return (squares / Double(values.count - 1)).squareRoot()
    }
}
