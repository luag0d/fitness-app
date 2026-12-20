import Foundation

/// One noted night for the sleep check on the PC (scripts/schlafcheck.sh): when the user fell
/// asleep and woke up, and when the band was off.
public struct SleepDiaryEntry: Equatable, Sendable {
    /// Time without the band, e.g. in the shower or while charging.
    public struct OffWrist: Equatable, Sendable {
        public let interval: DateInterval
        /// Free text after the times, may be empty.
        public let note: String
    }

    /// Line in the file, counted from 1.
    public let line: Int
    /// Start of the day of waking up.
    public let morning: Date
    public let asleep: Date
    public let awake: Date
    public let offWrist: [OffWrist]
}

/// Notes of own nights, the measure for the sleep check. The file is an input at the system
/// boundary: broken lines are reported with their number and skipped.
///
/// Format: one line per night, fields separated by `;`, lines starting with `#` are comments,
/// an optional header line has letters and no digit in its first field.
/// 1. date of the morning `YYYY-MM-DD`
/// 2. fell asleep `HH:MM`: from 12:00 on the evening before, otherwise on the morning
/// 3. woke up `HH:MM` on the morning
/// 4. optional: times without the band, separated by commas, each `HH:MM-HH:MM` with optional
///    text after it. They lie on the date of the line; one that ends before it starts ends on
///    the next day.
public enum SleepDiary {
    public struct Problem: Equatable, Sendable {
        public let line: Int
        public let message: String
    }

    /// Falling asleep from this hour on belongs to the evening before the morning.
    static let eveningHour = 12

    public static func parse(_ text: String, calendar: Calendar) -> (entries: [SleepDiaryEntry], problems: [Problem]) {
        var entries: [SleepDiaryEntry] = []
        var problems: [Problem] = []
        var firstLine = true
        let body = text.hasPrefix("\u{FEFF}") ? String(text.dropFirst()) : text
        for (index, raw) in body.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).enumerated() {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            var fields = line.split(separator: ";", omittingEmptySubsequences: false)
                .map { $0.trimmingCharacters(in: .whitespaces) }
            while fields.count > 3, fields.last?.isEmpty == true { fields.removeLast() }
            defer { firstLine = false }
            if firstLine, fields[0].contains(where: \.isLetter), !fields[0].contains(where: \.isNumber) { continue }
            do {
                let entry = try entry(fields, line: index + 1, calendar: calendar)
                if let earlier = entries.first(where: { $0.morning == entry.morning }) {
                    throw LineError("Datum steht schon in Zeile \(earlier.line)")
                }
                entries.append(entry)
            } catch {
                problems.append(Problem(line: index + 1, message: (error as? LineError)?.message ?? "\(error)"))
            }
        }
        return (entries.sorted { $0.morning < $1.morning }, problems)
    }

    /// Detected minus noted, in minutes. Negative: the method sees it earlier than noted.
    public struct Deviation: Equatable, Sendable {
        public let asleepMinutes: Double
        public let awakeMinutes: Double
    }

    public static func deviation(of window: DateInterval, from entry: SleepDiaryEntry) -> Deviation {
        Deviation(asleepMinutes: window.start.timeIntervalSince(entry.asleep) / 60,
                  awakeMinutes: window.end.timeIntervalSince(entry.awake) / 60)
    }

    /// Mean absolute and mean deviation over several nights.
    public struct Summary: Equatable, Sendable {
        public let nights: Int
        public let meanAbsolute: Double
        public let mean: Double

        /// nil without values.
        public init?(minutes: [Double]) {
            guard !minutes.isEmpty else { return nil }
            nights = minutes.count
            meanAbsolute = minutes.reduce(0) { $0 + abs($1) } / Double(minutes.count)
            mean = minutes.reduce(0, +) / Double(minutes.count)
        }
    }

    /// Minutes of `interval` without data, that is not covered by the worn stretches
    /// (`WearTime.segments`, in time order).
    public static func gapMinutes(in interval: DateInterval, worn: [DateInterval]) -> Double {
        SleepDetection.gaps(in: interval, worn: worn).reduce(0) { $0 + $1.duration } / 60
    }

    /// Gaps between worn stretches longer than `minimum` that no noted time without the band
    /// touches. Only noted days count: from falling asleep to the end of the morning's day.
    public static func unnotedGaps(worn: [DateInterval], entries: [SleepDiaryEntry], calendar: Calendar,
                                   minimum: TimeInterval = 5 * 60) -> [DateInterval] {
        let noted = entries.compactMap { entry -> DateInterval? in
            guard let end = calendar.date(byAdding: .day, value: 1, to: entry.morning) else { return nil }
            return DateInterval(start: min(entry.asleep, entry.morning), end: end)
        }
        let offWrist = entries.flatMap { $0.offWrist.map(\.interval) }
        func overlaps(_ first: DateInterval, _ second: DateInterval) -> Bool {
            first.start < second.end && second.start < first.end
        }
        return zip(worn, worn.dropFirst())
            .map { DateInterval(start: $0.end, end: $1.start) }
            .filter { gap in
                gap.duration > minimum && noted.contains { overlaps(gap, $0) }
                    && !offWrist.contains { overlaps(gap, $0) }
            }
    }

    private struct LineError: Error {
        let message: String
        init(_ message: String) { self.message = message }
    }

    private static func entry(_ fields: [String], line: Int, calendar: Calendar) throws -> SleepDiaryEntry {
        guard fields.count == 3 || fields.count == 4 else {
            throw LineError("erwartet Datum;eingeschlafen;aufgewacht;ohne Armband (das letzte Feld optional)")
        }
        let morning = try date(fields[0], calendar: calendar)
        guard let evening = calendar.date(byAdding: .day, value: -1, to: morning),
              let next = calendar.date(byAdding: .day, value: 1, to: morning) else {
            throw LineError("Datum „\(fields[0])“ lässt sich nicht berechnen")
        }
        let asleepTime = try time(fields[1])
        let asleep = try at(asleepTime.hour >= eveningHour ? evening : morning, asleepTime, calendar: calendar)
        let awake = try at(morning, try time(fields[2]), calendar: calendar)
        guard asleep < awake else { throw LineError("aufgewacht liegt nicht nach eingeschlafen") }

        var offWrist: [SleepDiaryEntry.OffWrist] = []
        let items = fields.count == 4 ? fields[3].split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } : []
        for item in items where !item.isEmpty {
            guard let dash = item.firstIndex(where: { $0 == "-" || $0 == "–" }) else {
                throw LineError("Zeitraum „\(item)“ ist nicht im Format HH:MM-HH:MM")
            }
            let rest = item[item.index(after: dash)...].trimmingCharacters(in: .whitespaces)
            let endText = rest.prefix { !$0.isWhitespace }
            let startTime = try time(item[..<dash].trimmingCharacters(in: .whitespaces))
            let endTime = try time(String(endText))
            guard startTime != endTime else { throw LineError("Zeitraum „\(item)“ hat keine Dauer") }
            let start = try at(morning, startTime, calendar: calendar)
            let end = try at(endTime < startTime ? next : morning, endTime, calendar: calendar)
            offWrist.append(.init(interval: DateInterval(start: start, end: end),
                                  note: rest.dropFirst(endText.count).trimmingCharacters(in: .whitespaces)))
        }
        return SleepDiaryEntry(line: line, morning: morning, asleep: asleep, awake: awake, offWrist: offWrist)
    }

    /// `YYYY-MM-DD` as the start of that day; impossible dates such as 2026-02-30 are refused.
    private static func date(_ text: String, calendar: Calendar) throws -> Date {
        let parts = text.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3, parts.map(\.count) == [4, 2, 2], parts.allSatisfy(isDigits),
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
              let date = calendar.date(from: DateComponents(year: year, month: month, day: day))
        else { throw LineError("Datum „\(text)“ ist nicht im Format JJJJ-MM-TT") }
        let check = calendar.dateComponents([.year, .month, .day], from: date)
        guard check.year == year, check.month == month, check.day == day else {
            throw LineError("Datum „\(text)“ gibt es nicht")
        }
        return calendar.startOfDay(for: date)
    }

    private struct Time: Equatable, Comparable {
        let hour: Int
        let minute: Int

        static func < (lhs: Time, rhs: Time) -> Bool { (lhs.hour, lhs.minute) < (rhs.hour, rhs.minute) }
    }

    /// `HH:MM`, the hour may have one digit.
    private static func time(_ text: String) throws -> Time {
        let parts = text.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2, (1...2).contains(parts[0].count), parts[1].count == 2, parts.allSatisfy(isDigits),
              let hour = Int(parts[0]), let minute = Int(parts[1]), hour < 24, minute < 60
        else { throw LineError("Uhrzeit „\(text)“ ist nicht im Format HH:MM") }
        return Time(hour: hour, minute: minute)
    }

    private static func isDigits(_ text: Substring) -> Bool {
        text.allSatisfy { $0.isASCII && $0.isNumber }
    }

    private static func at(_ day: Date, _ time: Time, calendar: Calendar) throws -> Date {
        guard let date = calendar.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: day) else {
            throw LineError("Uhrzeit \(time.hour):\(time.minute) lässt sich nicht berechnen")
        }
        return date
    }
}
