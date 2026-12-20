import Foundation

/// Numbers, durations and dates as text, in the language of the device.
enum DisplayFormat {
    static func duration(ms: Int) -> String {
        if ms < 1000 { return "\(ms) ms" }
        let seconds = ms / 1000
        if seconds < 60 { return "\(seconds) s" }
        let minutes = seconds / 60
        if minutes < 60 { return "\(minutes) min \(seconds % 60) s" }
        return "\(minutes / 60) h \(minutes % 60) min"
    }

    static func bytes(_ count: Int) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(count), countStyle: .file)
    }

    /// Size in megabytes (10^6 bytes) without unit, German: "4,2" below 10 MB, "128" from
    /// 10 MB on.
    static func megabytes(_ bytes: Int) -> String {
        let megabytes = Double(bytes) / 1_000_000
        // Decided on the rounded value, so 9.96 MB becomes "10" and not "10,0".
        let digits = (megabytes * 10).rounded() / 10 < 10 ? 1 : 0
        return megabytes.formatted(.number.precision(.fractionLength(digits)).locale(Locale(identifier: "de_DE")))
    }

    static func date(_ date: Date) -> String {
        date.formatted(date: .numeric, time: .shortened)
    }

    /// "07:39", with two-digit hours like the axis of the charts and the layout.
    static func time(_ date: Date) -> String {
        date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
    }

    /// "7 h 12 min", "46 min".
    static func hoursMinutes(_ minutes: Int) -> String {
        if minutes < 60 { return "\(minutes) min" }
        return minutes % 60 == 0 ? "\(minutes / 60) h" : "\(minutes / 60) h \(minutes % 60) min"
    }

    /// Number with at most the given decimal places, e.g. "7,5" or "14,8".
    static func number(_ value: Double, digits: Int = 0) -> String {
        value.formatted(.number.precision(.fractionLength(0...digits)))
    }

    /// Whole number with grouping, e.g. "1.840".
    static func count(_ value: Int) -> String {
        value.formatted(.number)
    }
}
