import Foundation

/// One night from position and heart rate together, as the app evaluates it: the sleep window
/// from the arm angle (`SleepDetection.night`) with the window from the heart rate
/// (`PulseSleepWindow`) as cross-check. The sleep check on the PC (scripts/schlafcheck.sh)
/// uses the same functions.
public enum SleepNights {
    /// The night that ends on the day of `morning`; nil if the arm angle finds no window.
    /// `motion` and `heart` may hold more than that night, each method picks its own day.
    public static func evaluate(motion: [MotionSample], heart: [HeartSample], morning: Date, calendar: Calendar,
                                perpendicular: ArmAngle.Axis = .z) -> SleepNight? {
        SleepDetection.night(motion: motion, morning: morning, calendar: calendar,
                             pulseWindow: pulseWindow(heart: heart, morning: morning, calendar: calendar),
                             perpendicular: perpendicular)
    }

    /// Sleep window from the heart rate alone for the night that ends on the day of `morning`,
    /// from the minute values of `heart`.
    public static func pulseWindow(heart: [HeartSample], morning: Date, calendar: Calendar) -> DateInterval? {
        PulseSleepWindow.detect(minutes: HeartDay.minutes(heart), morning: morning, calendar: calendar)
    }
}

/// Seconds of position and heart rate collected from historical records, as the store derives
/// them (`SQLiteStore.deriveMotion` and `deriveHeartRates`): only records of the confirmed
/// format version, heart rate only above 0, positions rounded as in the store, and of a second
/// read twice the value read last counts.
public struct RecordSeconds: Sendable {
    /// Records of another format version, skipped.
    public private(set) var otherVersions = 0
    private var motionRead: [MotionSample] = []
    private var heartRead: [HeartSample] = []

    public init() {}

    public mutating func add(_ record: HistoricalRecord) {
        guard record.version == HistoricalRecord.confirmedVersion else {
            otherVersions += 1
            return
        }
        if let motion = record.motion { motionRead.append(motion.stored) }
        if record.heartRate > 0 { heartRead.append(HeartSample(unix: record.unix, heartRate: record.heartRate)) }
    }

    /// Positions in time order, one per second.
    public func motionSamples() -> [MotionSample] {
        ArmAngle.normalized(motionRead)
    }

    /// Heart rates above 0 in time order, one per second.
    public func heartSamples() -> [HeartSample] {
        var ordered = heartRead
        if !zip(heartRead, heartRead.dropFirst()).allSatisfy({ $0.unix <= $1.unix }) {
            ordered = heartRead.enumerated()
                .sorted { ($0.element.unix, $0.offset) < ($1.element.unix, $1.offset) }
                .map(\.element)
        }
        var result: [HeartSample] = []
        result.reserveCapacity(ordered.count)
        for sample in ordered {
            if result.last?.unix == sample.unix { result[result.count - 1] = sample } else { result.append(sample) }
        }
        return result
    }
}
