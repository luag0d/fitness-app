import Foundation

/// When the band was worn, after docs/berechnungsgrundlagen.md 2.4: taken off, the band
/// records nothing, so a gap in the data means "not worn".
public enum WearTime {
    /// Gaps up to this length still count as worn. Own choice, docs/berechnungsgrundlagen.md
    /// 2.4, to be checked against own nights.
    public static let bridgedGap: TimeInterval = 60

    /// Worn stretches in time order. A gap is the time between the end of one second and the
    /// start of the next one with data; up to `maxGap` it is bridged. A stretch runs from the
    /// start of its first second to the end of its last second.
    public static func segments(_ samples: [MotionSample], maxGap: TimeInterval = bridgedGap) -> [DateInterval] {
        let seconds = ArmAngle.normalized(samples)
        guard let first = seconds.first else { return [] }
        var segments: [DateInterval] = []
        var start = Int(first.unix)
        var end = start + 1
        for sample in seconds.dropFirst() {
            let unix = Int(sample.unix)
            if TimeInterval(unix - end) > maxGap {
                segments.append(interval(start, end))
                start = unix
            }
            end = unix + 1
        }
        segments.append(interval(start, end))
        return segments
    }

    static func interval(_ start: Int, _ end: Int) -> DateInterval {
        DateInterval(start: Date(timeIntervalSince1970: TimeInterval(start)),
                     end: Date(timeIntervalSince1970: TimeInterval(end)))
    }
}

/// Mean arm angle of one epoch in degrees; nil without data in the epoch.
public struct AngleEpoch: Equatable, Sendable {
    public let start: Date
    public let angle: Double?
}

/// Arm angle after van Hees 2015 (docs/berechnungsgrundlagen.md 4.2, step 1).
public enum ArmAngle {
    /// Axis of the band that points away from the skin.
    public enum Axis: CaseIterable, Sendable {
        case x, y, z
    }

    /// Length of an epoch in seconds; epochs start at multiples of it in Unix time.
    public static let epochLength = 5
    /// Seconds on each side of the per-axis median: 5 seconds in all.
    static let medianRadius = 2

    /// Epochs of `epochLength` seconds without holes from the first to the last sample.
    /// Which axis is perpendicular to the skin is not known yet for the band, so it is a
    /// parameter.
    ///
    /// For every second with data, each axis is the median of the seconds with data in
    /// t − 2 … t + 2; with an even count the mean of the two middle values (own choice, 4.2).
    /// The angle is `atan(a_perp / √(a_1² + a_2²))` in degrees, as `atan2` so that a
    /// denominator of 0 gives ±90°. An epoch is the mean of the angles of its seconds.
    /// Seconds with a value that is not finite count as missing.
    public static func epochs(_ samples: [MotionSample], perpendicular: Axis = .z) -> [AngleEpoch] {
        let seconds = normalized(samples).filter { $0.x.isFinite && $0.y.isFinite && $0.z.isFinite }
        guard let first = seconds.first, let last = seconds.last else { return [] }
        let firstEpoch = Int(first.unix) / epochLength * epochLength
        let count = (Int(last.unix) / epochLength * epochLength - firstEpoch) / epochLength + 1
        var sums = [Double](repeating: 0, count: count)
        var counts = [Int](repeating: 0, count: count)

        var xs: [Double] = [], ys: [Double] = [], zs: [Double] = []
        var lower = 0, upper = 0
        for sample in seconds {
            let unix = Int(sample.unix)
            while Int(seconds[lower].unix) < unix - medianRadius { lower += 1 }
            while upper + 1 < seconds.count && Int(seconds[upper + 1].unix) <= unix + medianRadius { upper += 1 }
            xs.removeAll(keepingCapacity: true)
            ys.removeAll(keepingCapacity: true)
            zs.removeAll(keepingCapacity: true)
            for neighbour in seconds[lower...upper] {
                xs.append(neighbour.x)
                ys.append(neighbour.y)
                zs.append(neighbour.z)
            }
            let (x, y, z) = (median(&xs), median(&ys), median(&zs))
            let (perp, a1, a2): (Double, Double, Double) = switch perpendicular {
            case .x: (x, y, z)
            case .y: (y, x, z)
            case .z: (z, x, y)
            }
            let epoch = (unix / epochLength * epochLength - firstEpoch) / epochLength
            sums[epoch] += atan2(perp, (a1 * a1 + a2 * a2).squareRoot()) * 180 / .pi
            counts[epoch] += 1
        }
        return (0..<count).map { epoch in
            AngleEpoch(start: Date(timeIntervalSince1970: TimeInterval(firstEpoch + epoch * epochLength)),
                       angle: counts[epoch] > 0 ? sums[epoch] / Double(counts[epoch]) : nil)
        }
    }

    /// Samples in time order with one value per second; of duplicate seconds the last one in
    /// the input counts, as in the store.
    static func normalized(_ samples: [MotionSample]) -> [MotionSample] {
        var ordered = samples
        if !zip(samples, samples.dropFirst()).allSatisfy({ $0.unix <= $1.unix }) {
            ordered = samples.enumerated()
                .sorted { ($0.element.unix, $0.offset) < ($1.element.unix, $1.offset) }
                .map(\.element)
        }
        var result: [MotionSample] = []
        result.reserveCapacity(ordered.count)
        for sample in ordered {
            if result.last?.unix == sample.unix { result[result.count - 1] = sample } else { result.append(sample) }
        }
        return result
    }

    /// Median of a few values; sorts them in place.
    static func median(_ values: inout [Double]) -> Double {
        values.sort()
        let middle = values.count / 2
        return values.count % 2 == 1 ? values[middle] : (values[middle - 1] + values[middle]) / 2
    }
}

/// One night: the sleep window after van Hees 2018 and sleep within it after van Hees 2015
/// (docs/berechnungsgrundlagen.md 4.1 and 4.2). Own approximations, no medical values.
public struct SleepNight: Codable, Equatable, Sendable {
    /// Threshold for quiet epochs in degrees (van Hees 2018).
    public struct Threshold: Codable, Equatable, Sendable {
        /// 10th percentile of the day × 15, without bounds.
        public let raw: Double
        /// Bounded to 0.13 … 0.50° as in the lab validation of 2018 and in GGIR.
        public let bounded: Double
        /// The threshold in use: for now only the lower bound applies (docs/offene-funde.md).
        public let applied: Double
    }

    /// Version of the method. Stored nights of another version are computed again.
    public static let algorithmVersion = 1

    /// Start of the day of waking up in the calendar.
    public let morning: Date
    /// From falling asleep to waking up for good.
    public let window: DateInterval
    /// Sleep segments within the window, in time order.
    public let sleep: [DateInterval]
    /// Stretches within the window without data, so not worn (WearTime).
    public let gaps: [DateInterval]
    public let sleepMinutes: Int
    /// Window minus sleep, gaps included.
    public let wakeMinutes: Int
    public let awakenings: Int
    /// Sleep ÷ window × 100.
    public let efficiency: Double
    public let threshold: Threshold
    /// The window comes from the day from 18:00 to 18:00, because the one from the day from
    /// 12:00 to 12:00 ended between 11:00 and 12:00.
    public let eveningDay: Bool
    /// Sleep window from the heart rate (Perez-Pozuelo 2022), if there is one.
    public let pulseWindow: DateInterval?
    /// Falling asleep or waking up differs from the pulse window by more than
    /// `SleepDetection.uncertainOffset`.
    public let uncertain: Bool
}

/// Sleep window after van Hees 2018 and sleep within it after van Hees 2015,
/// docs/berechnungsgrundlagen.md 4.2.
public enum SleepDetection {
    /// The evaluation day runs from 12:00 to 12:00 and belongs to the morning of waking up.
    static let dayStartHour = 12
    /// A window that ends from 11:00 on is searched again on the day from 18:00 to 18:00.
    /// Rule from GGIR, docs/offene-funde.md ("Schlaffenster, das zwischen 11 und 12 Uhr endet").
    static let lateEndHour = 11
    static let eveningDayStartHour = 18
    /// Rolling median over the angle change: 5 minutes of epochs, centred as i − 30 … i + 29
    /// (own choice for the even width, 4.2).
    static let smoothingEpochs = 60
    /// Threshold: 10th percentile of the day (linear interpolation, own choice, 4.2) × 15.
    static let thresholdPercentile = 0.1
    static let thresholdFactor = 15.0
    /// Bounds from the lab validation of 2018 and GGIR. For now only the lower one is applied,
    /// own choice after docs/offene-funde.md ("Schwelle des Schlaffensters begrenzen").
    static let thresholdBounds = 0.13...0.50
    /// Quiet blocks have to be longer than this.
    static let minimumBlock = 30 * 60
    /// Gaps between quiet blocks shorter than this are bridged.
    static let maximumBridge = 60 * 60
    /// Sleep (2015): at least 5 minutes in which the angle never changes by more than 5°.
    static let maximumSleepChange = 5.0
    static let minimumSleep = 5 * 60
    /// Awakenings are wake stretches longer than this between two sleep segments (4.1). Wake
    /// before the first and after the last segment does not count: own choice, 4.1.
    static let minimumAwakening = 5 * 60
    /// A night is uncertain if falling asleep or waking up differs from the pulse window by
    /// more than this. Own choice, docs/berechnungsgrundlagen.md 4.2 ("Gegenprobe über den Puls").
    public static let uncertainOffset: TimeInterval = 60 * 60

    /// The night that ends on the day of `morning`; nil if no window is found or the window
    /// holds no sleep, e.g. on a restless day when the threshold grows with it. `motion` may
    /// hold more than that: only 12:00 of the day before to 18:00 of `morning` counts, the
    /// later hours for the day from 18:00 to 18:00. If that day finds no window, the one from
    /// 12:00 to 12:00 stays (own choice, 4.2).
    public static func night(motion: [MotionSample], morning: Date, calendar: Calendar,
                             pulseWindow: DateInterval?, perpendicular: ArmAngle.Axis = .z) -> SleepNight? {
        let morning = calendar.startOfDay(for: morning)
        guard let noonDay = day(morning: morning, hour: dayStartHour, calendar: calendar),
              let eveningDay = day(morning: morning, hour: eveningDayStartHour, calendar: calendar),
              let lateEnd = calendar.date(bySettingHour: lateEndHour, minute: 0, second: 0, of: morning)
        else { return nil }
        let from = noonDay.start.timeIntervalSince1970, to = eveningDay.end.timeIntervalSince1970
        let samples = motion.filter { TimeInterval($0.unix) >= from && TimeInterval($0.unix) < to }
        let worn = WearTime.segments(samples)
        let epochs = bridged(ArmAngle.epochs(samples, perpendicular: perpendicular), worn: worn)

        guard var found = window(epochs, in: noonDay) else { return nil }
        var fromEveningDay = false
        if found.window.end >= lateEnd, let evening = window(epochs, in: eveningDay) {
            found = evening
            fromEveningDay = true
        }

        // Sleep runs are searched over the whole day and then cut to the window, so that a run
        // across the edge of the window keeps counting. Runs that touch are one segment.
        // Own choice, 4.2.
        var sleep: [Range<Int>] = []
        for run in sleepRuns(found.grid.angles) {
            let clipped = run.clamped(to: found.block)
            if clipped.isEmpty { continue }
            if let last = sleep.last, last.upperBound == clipped.lowerBound {
                sleep[sleep.count - 1] = last.lowerBound..<clipped.upperBound
            } else {
                sleep.append(clipped)
            }
        }
        guard !sleep.isEmpty else { return nil }
        let window = found.window
        let sleepIntervals = sleep.map(found.grid.interval)
        let sleepSeconds = sleepIntervals.reduce(0) { $0 + $1.duration }
        let sleepMinutes = Int((sleepSeconds / 60).rounded())
        let awakenings = zip(sleep, sleep.dropFirst()).filter {
            ($1.lowerBound - $0.upperBound) * ArmAngle.epochLength > minimumAwakening
        }.count
        return SleepNight(
            morning: morning,
            window: window,
            sleep: sleepIntervals,
            gaps: gaps(in: window, worn: worn),
            sleepMinutes: sleepMinutes,
            wakeMinutes: Int((window.duration / 60).rounded()) - sleepMinutes,
            awakenings: awakenings,
            efficiency: sleepSeconds / window.duration * 100,
            threshold: found.threshold,
            eveningDay: fromEveningDay,
            pulseWindow: pulseWindow,
            uncertain: isUncertain(window, pulseWindow: pulseWindow)
        )
    }

    /// Epochs without data within a worn stretch, that is in a gap of at most
    /// `WearTime.bridgedGap`, keep the angle before them, so that a short dropout ends neither a
    /// quiet block nor a sleep run. Longer gaps stay without data (own choice, 4.2).
    static func bridged(_ epochs: [AngleEpoch], worn: [DateInterval]) -> [AngleEpoch] {
        var result = epochs
        var segment = 0
        var previous: Double?
        for (index, epoch) in epochs.enumerated() {
            if let angle = epoch.angle {
                previous = angle
                continue
            }
            let end = epoch.start.addingTimeInterval(TimeInterval(ArmAngle.epochLength))
            while segment < worn.count && worn[segment].end < end { segment += 1 }
            if segment < worn.count, worn[segment].start <= epoch.start, let previous {
                result[index] = AngleEpoch(start: epoch.start, angle: previous)
            }
        }
        return result
    }

    /// Evaluation day from `hour` on the day before `morning` to `hour` on `morning`, from the
    /// calendar, so that it has 23 or 25 hours when the clocks change.
    static func day(morning: Date, hour: Int, calendar: Calendar) -> DateInterval? {
        guard let previous = calendar.date(byAdding: .day, value: -1, to: morning),
              let start = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: previous),
              let end = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: morning),
              start < end
        else { return nil }
        return DateInterval(start: start, end: end)
    }

    /// Epoch angles of one evaluation day without holes; slot 0 starts at `start` (Unix time).
    struct DayGrid {
        let start: Int
        let angles: [Double?]

        init(_ epochs: [AngleEpoch], day: DateInterval) {
            let length = ArmAngle.epochLength
            start = Int(day.start.timeIntervalSince1970) / length * length
            let count = (Int(day.end.timeIntervalSince1970) - start + length - 1) / length
            var angles = [Double?](repeating: nil, count: count)
            if let first = epochs.first {
                let offset = (Int(first.start.timeIntervalSince1970) - start) / length
                for (index, epoch) in epochs.enumerated() where angles.indices.contains(index + offset) {
                    angles[index + offset] = epoch.angle
                }
            }
            self.angles = angles
        }

        func interval(_ slots: Range<Int>) -> DateInterval {
            WearTime.interval(start + slots.lowerBound * ArmAngle.epochLength,
                              start + slots.upperBound * ArmAngle.epochLength)
        }
    }

    struct DayWindow {
        let grid: DayGrid
        let block: Range<Int>
        let threshold: SleepNight.Threshold
        var window: DateInterval { grid.interval(block) }
    }

    /// Sleep window of one evaluation day after van Hees 2018; nil without a quiet block.
    static func window(_ epochs: [AngleEpoch], in day: DateInterval) -> DayWindow? {
        let grid = DayGrid(epochs, day: day)
        let angles = grid.angles
        var changes = [Double?](repeating: nil, count: angles.count)
        for index in angles.indices.dropFirst() {
            if let angle = angles[index], let previous = angles[index - 1] { changes[index] = abs(angle - previous) }
        }
        var smoothed = slidingMedian(changes, before: smoothingEpochs / 2, after: smoothingEpochs / 2 - 1)
        // Epochs without data are never quiet and do not count for the threshold (own choice, 4.2).
        for index in angles.indices where angles[index] == nil { smoothed[index] = nil }
        let values = smoothed.compactMap { $0 }.sorted()
        guard !values.isEmpty else { return nil }
        let threshold = threshold(percentile: quantile(values, thresholdPercentile))
        let quiet = smoothed.map { $0.map { $0 < threshold.applied } ?? false }
        guard let block = longestBlock(quiet) else { return nil }
        return DayWindow(grid: grid, block: block, threshold: threshold)
    }

    /// Threshold from the 10th percentile: raw, bounded, and applied with the lower bound only.
    static func threshold(percentile: Double) -> SleepNight.Threshold {
        let raw = percentile * thresholdFactor
        return SleepNight.Threshold(
            raw: raw,
            bounded: min(max(raw, thresholdBounds.lowerBound), thresholdBounds.upperBound),
            applied: max(raw, thresholdBounds.lowerBound)
        )
    }

    /// Keeps quiet runs longer than 30 minutes, joins those less than 60 minutes apart and
    /// returns the longest; of equally long ones the first (own choice, 4.2).
    static func longestBlock(_ quiet: [Bool]) -> Range<Int>? {
        var blocks: [Range<Int>] = []
        for run in runs(quiet) where run.count * ArmAngle.epochLength > minimumBlock {
            if let last = blocks.last, (run.lowerBound - last.upperBound) * ArmAngle.epochLength < maximumBridge {
                blocks[blocks.count - 1] = last.lowerBound..<run.upperBound
            } else {
                blocks.append(run)
            }
        }
        var longest: Range<Int>?
        for block in blocks where block.count > (longest?.count ?? 0) { longest = block }
        return longest
    }

    /// Sleep after van Hees 2015: runs of at least 5 minutes in which the angle changes by at
    /// most 5° from one epoch to the next. Epochs without data end a run and are no sleep
    /// (own choice, 4.2).
    static func sleepRuns(_ angles: [Double?]) -> [Range<Int>] {
        var runs: [Range<Int>] = []
        var start: Int?
        for index in angles.indices {
            if start != nil, let angle = angles[index], let previous = angles[index - 1],
               abs(angle - previous) <= maximumSleepChange { continue }
            if let open = start { runs.append(open..<index) }
            start = angles[index] == nil ? nil : index
        }
        if let open = start { runs.append(open..<angles.count) }
        return runs.filter { $0.count * ArmAngle.epochLength >= minimumSleep }
    }

    /// Maximal runs of true values.
    static func runs(_ flags: [Bool]) -> [Range<Int>] {
        var runs: [Range<Int>] = []
        var start: Int?
        for (index, flag) in flags.enumerated() {
            if flag, start == nil { start = index }
            if !flag, let open = start {
                runs.append(open..<index)
                start = nil
            }
        }
        if let open = start { runs.append(open..<flags.count) }
        return runs
    }

    /// Parts of `window` not covered by worn stretches.
    static func gaps(in window: DateInterval, worn: [DateInterval]) -> [DateInterval] {
        var gaps: [DateInterval] = []
        var cursor = window.start
        for segment in worn where segment.end > cursor && segment.start < window.end {
            if segment.start > cursor { gaps.append(DateInterval(start: cursor, end: segment.start)) }
            cursor = segment.end
        }
        if cursor < window.end { gaps.append(DateInterval(start: cursor, end: window.end)) }
        return gaps
    }

    static func isUncertain(_ window: DateInterval, pulseWindow: DateInterval?) -> Bool {
        guard let pulseWindow else { return false }
        return abs(window.start.timeIntervalSince(pulseWindow.start)) > uncertainOffset
            || abs(window.end.timeIntervalSince(pulseWindow.end)) > uncertainOffset
    }

    /// Median of the values present in `values[i − before … i + after]` for every i; nil where
    /// that stretch holds no value. Keeps the window sorted, so it stays fast for long series.
    static func slidingMedian(_ values: [Double?], before: Int, after: Int) -> [Double?] {
        var window: [Double] = []
        var result = [Double?](repeating: nil, count: values.count)
        var next = 0
        for index in values.indices {
            while next < values.count && next <= index + after {
                if let value = values[next] { window.insert(value, at: lowerBound(value, in: window)) }
                next += 1
            }
            if index - before - 1 >= 0, let value = values[index - before - 1] {
                window.remove(at: lowerBound(value, in: window))
            }
            guard !window.isEmpty else { continue }
            let middle = window.count / 2
            result[index] = window.count % 2 == 1 ? window[middle] : (window[middle - 1] + window[middle]) / 2
        }
        return result
    }

    static func lowerBound(_ value: Double, in sorted: [Double]) -> Int {
        var low = 0, high = sorted.count
        while low < high {
            let middle = (low + high) / 2
            if sorted[middle] < value { low = middle + 1 } else { high = middle }
        }
        return low
    }

    /// Quantile of sorted values with linear interpolation, as in fieldcheck.
    static func quantile(_ sorted: [Double], _ q: Double) -> Double {
        let position = q * Double(sorted.count - 1)
        let lower = Int(position)
        let upper = min(lower + 1, sorted.count - 1)
        return sorted[lower] + (sorted[upper] - sorted[lower]) * (position - Double(lower))
    }
}
