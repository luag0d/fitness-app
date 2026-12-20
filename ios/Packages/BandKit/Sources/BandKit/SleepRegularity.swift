import Foundation

/// How regular sleep is (docs/berechnungsgrundlagen.md 4.6): the Sleep Regularity Index
/// (Phillips 2017) and the spread of the sleep onset time.
public enum SleepRegularity {
    /// Pairs are minutes exactly this far apart.
    static let minutesPerDay = 24 * 60
    /// The SRI needs at least 120 hours of valid pairs (Windred 2024).
    public static let minimumValidPairs = 120 * 60
    /// Calendar days with more invalid minutes drop out completely, as in GGIR.
    public static let maximumInvalidMinutesPerDay = 6 * 60
    /// Wake shorter than this between two sleep segments counts as sleep, as in the
    /// package sleepreg (own choice).
    public static let shortWakeMinutes = 30
    /// The onset spread needs at least this many nights (own choice, matching the SRI).
    public static let minimumNights = 5

    private enum State { case invalid, wake, sleep }

    /// Sleep Regularity Index from −100 to 100 over the minutes from `from` to `to`.
    /// A minute is sleep if it starts in `sleep`, wake if it starts in `worn` and not in
    /// `sleep`, otherwise invalid. Pairs are minutes 24 hours apart in absolute time, also
    /// across a change of the clocks, and count only if both minutes are valid.
    /// nil below `minimumValidPairs`.
    public static func sri(sleep: [DateInterval], worn: [DateInterval], from: Date, to: Date,
                           calendar: Calendar) -> Double? {
        let count = minuteIndex(to, from: from)
        guard count > minutesPerDay else { return nil }
        var states = [State](repeating: .invalid, count: count)
        mark(worn, as: .wake, in: &states, from: from)
        mark(sleep, as: .sleep, in: &states, from: from)
        bridgeShortWake(&states)
        dropIncompleteDays(&states, from: from, calendar: calendar)

        var valid = 0
        var matching = 0
        for index in 0..<(count - minutesPerDay) {
            let first = states[index]
            let second = states[index + minutesPerDay]
            guard first != .invalid, second != .invalid else { continue }
            valid += 1
            if first == second { matching += 1 }
        }
        guard valid >= minimumValidPairs else { return nil }
        return -100 + 200 * Double(matching) / Double(valid)
    }

    /// Sample standard deviation (n − 1) of the sleep onset times in minutes, meant for the
    /// last 7 nights. Times count in minutes from 12:00 noon in `calendar`, so 23:30 and
    /// 00:30 lie one hour apart and not 23. No grades after Huang 2020.
    /// nil below `minimumNights`.
    public static func onsetSpreadMinutes(onsets: [Date], calendar: Calendar) -> Double? {
        guard onsets.count >= minimumNights else { return nil }
        let values = onsets.map { onset in
            let time = calendar.dateComponents([.hour, .minute, .second], from: onset)
            let minuteOfDay = Double((time.hour ?? 0) * 60 + (time.minute ?? 0)) + Double(time.second ?? 0) / 60
            return (minuteOfDay + Double(minutesPerDay / 2)).truncatingRemainder(dividingBy: Double(minutesPerDay))
        }
        let mean = values.reduce(0, +) / Double(values.count)
        let squares = values.reduce(0) { $0 + ($1 - mean) * ($1 - mean) }
        return (squares / Double(values.count - 1)).squareRoot()
    }

    /// Index of the first minute that starts at or after `date`. Minute i starts at `from` + i min.
    private static func minuteIndex(_ date: Date, from: Date) -> Int {
        max(0, Int((date.timeIntervalSince(from) / 60).rounded(.up)))
    }

    private static func mark(_ intervals: [DateInterval], as state: State, in states: inout [State], from: Date) {
        for interval in intervals {
            let lower = min(states.count, minuteIndex(interval.start, from: from))
            let upper = min(states.count, minuteIndex(interval.end, from: from))
            for index in lower..<upper { states[index] = state }
        }
    }

    /// Wake shorter than `shortWakeMinutes` with sleep right before and after becomes sleep.
    private static func bridgeShortWake(_ states: inout [State]) {
        var index = 0
        while index < states.count {
            guard states[index] == .wake else {
                index += 1
                continue
            }
            var end = index
            while end < states.count && states[end] == .wake { end += 1 }
            if index > 0, end < states.count, states[index - 1] == .sleep, states[end] == .sleep,
               end - index < shortWakeMinutes {
                for minute in index..<end { states[minute] = .sleep }
            }
            index = end
        }
    }

    /// Calendar days (midnight to midnight) with more than `maximumInvalidMinutesPerDay`
    /// invalid minutes become invalid as a whole. Only the part of a day in the range counts.
    private static func dropIncompleteDays(_ states: inout [State], from: Date, calendar: Calendar) {
        var day = calendar.startOfDay(for: from)
        var lower = 0
        while lower < states.count {
            guard let next = calendar.date(byAdding: .day, value: 1, to: day), next > day else { return }
            let upper = min(states.count, minuteIndex(next, from: from))
            if states[lower..<upper].filter({ $0 == .invalid }).count > maximumInvalidMinutesPerDay {
                for index in lower..<upper { states[index] = .invalid }
            }
            day = next
            lower = upper
        }
    }
}
