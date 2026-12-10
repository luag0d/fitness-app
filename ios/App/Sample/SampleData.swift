import Foundation

/// Made-up values for Heute, Schlaf and Verlauf until the evaluation exists. Every screen
/// that shows them carries the notice "Beispielwerte, Auswertung folgt". Nothing here is
/// a measurement; the numbers only show what the screens will look like.
enum SampleData {
    static var calendar: Calendar { Calendar.current }

    // MARK: Heute

    static let recoveryLabel = "Normal"
    static let sleepMinutes = 432
    static let strain = 62.0
    static let strainAverage = 55.0
    static let pulseNow = 71
    static let pulseLow = 51
    static let pulseMean = 68
    static let pulseHigh = 152
    static let hrv = 48.0
    static let hrvRange = 41.0...55.0
    static let restingHeartRate = 54.0
    static let restingBaseline = 53.0
    static let restingRange = 51.0...56.0

    /// Pulse per hour of today, nil for hours still to come.
    static func pulseToday(now: Date) -> [TrendPoint] {
        let start = calendar.startOfDay(for: now)
        let values: [Double] = [58, 56, 54, 55, 53, 56, 59, 68, 78, 74, 80, 72, 83, 76, 71, 79, 75, 82, 116, 150, 96, 86, 78, 71]
        let currentHour = calendar.component(.hour, from: now)
        return values.enumerated().map { hour, value in
            TrendPoint(date: calendar.date(byAdding: .hour, value: hour, to: start) ?? start,
                       value: hour <= currentHour ? value : nil)
        }
    }

    /// Minutes of moderate or vigorous movement per day of this week, nil for days to come.
    static func movementThisWeek(now: Date) -> [TrendPoint] {
        let start = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? calendar.startOfDay(for: now)
        let values: [Double] = [34, 62, 0, 41, 18, 55, 27]
        let today = calendar.startOfDay(for: now)
        return (0..<7).map { offset in
            let day = calendar.date(byAdding: .day, value: offset, to: start) ?? start
            return TrendPoint(date: day, value: day <= today ? values[offset] : nil)
        }
    }

    /// Activation at rest from 7 to 21 o'clock, one cell per half hour.
    static let activation: [ActivationLevel] = [
        .normal, .normal, .normal, .normal, .normal, .moving, .moving,
        .normal, .normal, .normal, .normal, .normal, .raised, .high,
        .high, .raised, .normal, .normal, .normal, .normal, .normal,
        .moving, .moving, .moving, .afterTraining, .afterTraining, .afterTraining, .afterTraining,
    ]

    // MARK: Schlaf

    static let bedtime = (hour: 23, minute: 41)
    static let sleepSegments = [
        SleepSegment(minutes: 96, asleep: true),
        SleepSegment(minutes: 9, asleep: false),
        SleepSegment(minutes: 148, asleep: true),
        SleepSegment(minutes: 22, asleep: false),
        SleepSegment(minutes: 121, asleep: true),
        SleepSegment(minutes: 15, asleep: false),
        SleepSegment(minutes: 67, asleep: true),
    ]
    static let sleepEfficiency = 90
    static let awakeMinutes = 46
    static let awakenings = 3
    static let respiratoryRate = 14.8
    static let onsetSpreadMinutes = 34

    /// Falling asleep and waking up in hours after 22:00, oldest night first.
    static func sleepWindows(now: Date) -> [SleepWindow] {
        let times: [(Double, Double)] = [(1.4, 9.3), (1.9, 9.6), (2.6, 10.2), (1.2, 9.0), (1.7, 9.7), (3.1, 10.9), (1.7, 9.7)]
        let today = calendar.startOfDay(for: now)
        return times.enumerated().map { index, time in
            let day = calendar.date(byAdding: .day, value: index - times.count + 1, to: today) ?? today
            return SleepWindow(label: day.formatted(.dateTime.weekday(.abbreviated)), start: time.0, end: time.1)
        }
    }

    // MARK: Verlauf

    /// One value per day over the last `days` days, today last. Smooth waves plus a fixed
    /// pattern, so the charts look alike on every start.
    static func series(days: Int, base: Double, amplitude: Double, phase: Double, now: Date,
                       digits: Int = 0) -> [TrendPoint] {
        let today = calendar.startOfDay(for: now)
        let pattern: [Double] = [0.3, -0.5, 0.8, -0.2, 0.1, -0.9, 0.6, -0.4, 0.2, 0.7, -0.6, 0.0, 0.4]
        let scale = pow(10, Double(digits))
        return (0..<days).map { index in
            let day = calendar.date(byAdding: .day, value: index - days + 1, to: today) ?? today
            let x = Double(index) + phase
            let wave = sin(x / 4.5) * 0.6 + sin(x / 11) * 0.4
            let value = base + amplitude * (wave + pattern[(index + Int(phase)) % pattern.count] * 0.5)
            return TrendPoint(date: day, value: (value * scale).rounded() / scale)
        }
    }

    static func hrvSeries(days: Int, now: Date) -> [TrendPoint] {
        series(days: days, base: 48, amplitude: 6, phase: 3, now: now)
    }

    static func restingSeries(days: Int, now: Date) -> [TrendPoint] {
        series(days: days, base: 54, amplitude: 2, phase: 7, now: now)
    }

    static func sleepHoursSeries(days: Int, now: Date) -> [TrendPoint] {
        series(days: days, base: 7.3, amplitude: 0.6, phase: 1, now: now, digits: 1)
    }

    static func strainSeries(days: Int, now: Date) -> [TrendPoint] {
        series(days: days, base: 50, amplitude: 18, phase: 5, now: now)
    }

    static func breathingSeries(days: Int, now: Date) -> [TrendPoint] {
        series(days: days, base: 14.8, amplitude: 0.3, phase: 9, now: now, digits: 1)
    }
}
