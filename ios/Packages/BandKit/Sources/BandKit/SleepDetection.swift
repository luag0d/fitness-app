import Foundation

/// When the band was worn, after docs/berechnungsgrundlagen.md 2.4: taken off, the band
/// records nothing, so a gap in the data means "not worn".
public enum WearTime {
    /// Gaps up to this length still count as worn. Own choice, docs/berechnungsgrundlagen.md
    /// 4.2 ("Offene Punkte"), to be checked against own nights.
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
