// Sleep check of own nights (docs/etappe-2-tragezeit-und-schlaf.md, part C): computes sleep
// from an export of the app with the same functions as the app and compares it with own
// notes. Prints no raw values, but times of single nights: the output is health data and does
// not belong in the repo either. Run through scripts/schlafcheck.sh; export and notes lie
// outside the repo.

import BandKit
import Foundation

let arguments = CommandLine.arguments
guard arguments.count == 2 || arguments.count == 3 else {
    print("Aufruf: sleepcheck <export.ndjson.gz> [notizen.csv]")
    exit(2)
}

let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: ProcessInfo.processInfo.environment["FELDCHECK_TZ"] ?? "Europe/Berlin") ?? .current
    return calendar
}()

// MARK: - Einlesen

var seconds = RecordSeconds()
let stats: ExportRecordStats
do {
    stats = try Exporter.forEachRecord(in: URL(fileURLWithPath: arguments[1])) { seconds.add($0) }
} catch {
    print("Export lässt sich nicht lesen: \(error)")
    exit(1)
}
let motion = seconds.motionSamples()
let heart = seconds.heartSamples()

var diary: [SleepDiaryEntry] = []
var diaryProblems: [SleepDiary.Problem] = []
if arguments.count == 3 {
    guard let data = FileManager.default.contents(atPath: arguments[2]),
          let text = String(data: data, encoding: .utf8) else {
        print("Notizen lassen sich nicht lesen, erwartet wird eine Textdatei in UTF-8.")
        exit(1)
    }
    (diary, diaryProblems) = SleepDiary.parse(text, calendar: calendar)
}

// MARK: - Hilfen

func day(_ date: Date) -> String {
    let weekdays = ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"]
    let parts = calendar.dateComponents([.weekday, .day, .month], from: date)
    return String(format: "%@ %02d.%02d.", weekdays[(parts.weekday ?? 1) - 1], parts.day ?? 0, parts.month ?? 0)
}

func clock(_ date: Date) -> String {
    let parts = calendar.dateComponents([.hour, .minute], from: date)
    return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
}

func span(_ interval: DateInterval?) -> String {
    interval.map { "\(clock($0.start))–\(clock($0.end))" } ?? "–"
}

func minutes(_ seconds: TimeInterval) -> String { "\(Int((seconds / 60).rounded())) min" }

func signed(_ minutes: Double?) -> String {
    minutes.map { String(format: "%+d", Int($0.rounded())) } ?? "–"
}

func number(_ value: Double, _ digits: Int) -> String { String(format: "%.\(digits)f", value) }

/// Cells padded to their column width, the last one as it is.
func row(_ cells: [String], _ widths: [Int]) -> String {
    zip(cells, widths).enumerated().map { index, cell in
        index == cells.count - 1 ? cell.0 : cell.0.padding(toLength: max(cell.1, cell.0.count + 1), withPad: " ", startingAt: 0)
    }.joined()
}

/// Index of the first sample at or after `date`; `samples` are sorted by time.
func index<T>(_ samples: [T], _ unix: (T) -> UInt32, atOrAfter date: Date) -> Int {
    var low = 0, high = samples.count
    while low < high {
        let middle = (low + high) / 2
        if TimeInterval(unix(samples[middle])) < date.timeIntervalSince1970 { low = middle + 1 } else { high = middle }
    }
    return low
}

func slice<T>(_ samples: [T], _ unix: (T) -> UInt32, from: Date, to: Date) -> [T] {
    Array(samples[index(samples, unix, atOrAfter: from)..<index(samples, unix, atOrAfter: to)])
}

func median(_ values: [Double]) -> Double {
    let sorted = values.sorted()
    let middle = sorted.count / 2
    return sorted.count % 2 == 1 ? sorted[middle] : (sorted[middle - 1] + sorted[middle]) / 2
}

/// Median and median absolute deviation of the magnitude √(x² + y² + z²) of the seconds within
/// `segments` (in time order); nil without such seconds.
func magnitude(_ samples: [MotionSample], in segments: [DateInterval]) -> (median: Double, mad: Double)? {
    var values: [Double] = []
    var segment = 0
    for sample in samples {
        let date = sample.date
        while segment < segments.count && segments[segment].end <= date { segment += 1 }
        guard segment < segments.count else { break }
        if segments[segment].start <= date {
            values.append((sample.x * sample.x + sample.y * sample.y + sample.z * sample.z).squareRoot())
        }
    }
    guard !values.isEmpty else { return nil }
    let middle = median(values)
    return (middle, median(values.map { abs($0 - middle) }))
}

// MARK: - Überblick

print("# Schlaf-Check")
print("Zeitzone: \(calendar.timeZone.identifier). Eigene Näherungen, keine medizinischen Messwerte.")
print("Pakete: \(stats.notifications), Frames: \(stats.frames.frames), CRC-Fehler: \(stats.frames.crcErrors)")
print("Sekunden mit Lage: \(motion.count), mit Puls: \(heart.count), Datensätze anderer Version: \(seconds.otherVersions)")
// A worn sensor always measures about 1 g; much less hints at zeros from the band (offene-funde.md).
let weak = motion.filter { ($0.x * $0.x + $0.y * $0.y + $0.z * $0.z).squareRoot() < 0.5 }.count
print("Sekunden mit Betrag der Lage unter 0.5 g: \(weak)")
if arguments.count == 3 {
    print("Notizen: \(diary.count) Nächte, übersprungene Zeilen: \(diaryProblems.count)")
    for problem in diaryProblems { print("  Zeile \(problem.line): \(problem.message)") }
}
guard let first = motion.first, let last = motion.last else {
    print("Keine Lage im Export, Ende.")
    exit(0)
}
print("Zeitraum: \(day(first.date)) \(clock(first.date)) bis \(day(last.date)) \(clock(last.date))")

var days: [Date] = []
var nextDay = calendar.startOfDay(for: first.date)
while nextDay <= last.date {
    days.append(nextDay)
    guard let following = calendar.date(byAdding: .day, value: 1, to: nextDay), following > nextDay else { break }
    nextDay = following
}

// MARK: - Nächte

struct Evaluated {
    let morning: Date
    let night: SleepNight?
    let pulse: DateInterval?
    let x: DateInterval?
    let y: DateInterval?
    let magnitude: (median: Double, mad: Double)?
}

let nights = days.map { morning -> Evaluated in
    // Each method picks its own day within this: from 12:00 the day before to 18:00 on the morning at most.
    let from = calendar.date(byAdding: .day, value: -1, to: morning) ?? morning
    let to = calendar.date(byAdding: .day, value: 1, to: morning) ?? morning
    let nightMotion = slice(motion, \.unix, from: from, to: to)
    let nightHeart = slice(heart, \.unix, from: from, to: to)
    func evaluate(_ axis: ArmAngle.Axis) -> SleepNight? {
        SleepNights.evaluate(motion: nightMotion, heart: nightHeart, morning: morning, calendar: calendar,
                             perpendicular: axis)
    }
    let night = evaluate(.z)
    let pulse = if let night { night.pulseWindow } else {
        SleepNights.pulseWindow(heart: nightHeart, morning: morning, calendar: calendar)
    }
    return Evaluated(morning: morning, night: night, pulse: pulse, x: evaluate(.x)?.window, y: evaluate(.y)?.window,
                     magnitude: night.flatMap { magnitude(nightMotion, in: $0.sleep) })
}

print("")
print("## Nächte (Lage mit Achse z, Morgen des Aufwachens)")
let nightWidths = [11, 13, 13, 8, 9, 6, 6, 26, 7, 14, 8]
print(row(["Morgen", "Lage z", "Puls", "Schlaf", "Wach", "Aufw.", "Eff.", "Schwelle roh/begr./angew.", "18–18",
           "Lücken", "unsicher"], nightWidths))
for evaluated in nights {
    guard let night = evaluated.night else {
        print(row([day(evaluated.morning), "–", span(evaluated.pulse), "keine Nacht aus der Lage"], nightWidths))
        continue
    }
    let threshold = night.threshold
    let gapSeconds = night.gaps.reduce(0) { $0 + $1.duration }
    print(row([
        day(night.morning), span(night.window), span(evaluated.pulse),
        String(format: "%d:%02d h", night.sleepMinutes / 60, night.sleepMinutes % 60),
        "\(night.wakeMinutes) min", "\(night.awakenings)", "\(number(night.efficiency, 0)) %",
        "\(number(threshold.raw, 3))/\(number(threshold.bounded, 3))/\(number(threshold.applied, 3))",
        night.eveningDay ? "ja" : "nein", "\(night.gaps.count) / \(minutes(gapSeconds))",
        night.uncertain ? "unsicher" : "nein",
    ], nightWidths))
}

print("")
print("## Achsen im Vergleich und Betrag der Lage im Schlaf")
let axisWidths = [11, 13, 13, 13, 15, 8]
print(row(["Morgen", "Lage z", "Lage x", "Lage y", "Betrag Median", "MAD"], axisWidths))
for evaluated in nights {
    let size = evaluated.magnitude
    print(row([day(evaluated.morning), span(evaluated.night?.window), span(evaluated.x), span(evaluated.y),
               size.map { "\(number($0.median, 3)) g" } ?? "–", size.map { "\(number($0.mad, 3)) g" } ?? "–"],
              axisWidths))
}

// MARK: - Tragezeit

let worn = WearTime.segments(motion)
var gapsByDay: [Date: [TimeInterval]] = [:]
for (before, after) in zip(worn, worn.dropFirst()) {
    gapsByDay[calendar.startOfDay(for: before.end), default: []].append(after.start.timeIntervalSince(before.end))
}
print("")
print("## Tragezeit je Tag (Lücken bis 60 s gelten als getragen, Lücken zählen am Tag ihres Beginns)")
let wearWidths = [11, 10, 8, 8]
print(row(["Tag", "getragen", "Lücken", "längste"], wearWidths))
for start in days {
    let dayInterval = DateInterval(start: start, end: calendar.date(byAdding: .day, value: 1, to: start) ?? start)
    let wornSeconds = worn.reduce(0) { $0 + ($1.intersection(with: dayInterval)?.duration ?? 0) }
    let gaps = gapsByDay[start] ?? []
    print(row([day(start), "\(number(wornSeconds / 3600, 1)) h", "\(gaps.count)", gaps.max().map(minutes) ?? "–"],
              wearWidths))
}

// MARK: - Über alle Nächte

let found = nights.compactMap(\.night)
print("")
print("## Über alle Nächte")
print("Nächte mit Fenster aus der Lage: \(found.count) von \(nights.count)")
let below = found.filter { $0.threshold.raw < $0.threshold.bounded }.count
let above = found.filter { $0.threshold.raw > $0.threshold.bounded }.count
print("Schwelle roh unter 0.13°: \(below) Nächte, über 0.50°: \(above) Nächte")
// Like the app over the last 7 nights (4.6): over more nights the deviation comes out larger.
let recent = found.suffix(7)
if let spread = SleepRegularity.onsetSpreadMinutes(onsets: recent.map(\.window.start), calendar: calendar) {
    print("Streuung der Einschlafzeit: \(Int(spread.rounded())) min (Standardabweichung über die letzten \(recent.count) Nächte)")
} else {
    print("Streuung der Einschlafzeit: zu wenige Nächte (mindestens \(SleepRegularity.minimumNights))")
}
if let lastDay = days.last, let end = calendar.date(byAdding: .day, value: 1, to: lastDay),
   let sri = SleepRegularity.sri(sleep: found.flatMap(\.sleep), worn: worn, from: days[0], to: end, calendar: calendar) {
    print("SRI: \(number(sri, 0))")
} else {
    print("SRI: noch zu wenige gültige Paare (mindestens \(SleepRegularity.minimumValidPairs / 60) h)")
}

// MARK: - Vergleich mit den Notizen

guard arguments.count == 3 else { exit(0) }

print("")
print("## Vergleich mit den Notizen (erkannt minus notiert, in Minuten)")
let methods = ["Lage z", "Lage x", "Lage y", "Puls"]
var asleepDeviations = [[Double]](repeating: [], count: methods.count)
var awakeDeviations = [[Double]](repeating: [], count: methods.count)
let compareWidths = [11, 13, 11, 5, 5, 8, 8, 5, 5, 8]
print(row(["Morgen", "notiert", "Einschl. z", "x", "y", "Puls", "Aufw. z", "x", "y", "Puls"], compareWidths))
for entry in diary {
    let evaluated = nights.first { $0.morning == entry.morning }
    let windows = [evaluated?.night?.window, evaluated?.x, evaluated?.y, evaluated?.pulse]
    let deviations = windows.map { $0.map { SleepDiary.deviation(of: $0, from: entry) } }
    for (method, deviation) in deviations.enumerated() {
        guard let deviation else { continue }
        asleepDeviations[method].append(deviation.asleepMinutes)
        awakeDeviations[method].append(deviation.awakeMinutes)
    }
    print(row([day(entry.morning), span(DateInterval(start: entry.asleep, end: entry.awake))]
              + deviations.map { signed($0?.asleepMinutes) } + deviations.map { signed($0?.awakeMinutes) },
              compareWidths))
}

print("")
print("Je Verfahren: Zahl der Nächte, mittlere absolute und mittlere Abweichung")
let summaryWidths = [10, 34, 34]
print(row(["Verfahren", "Einschlafen", "Aufwachen"], summaryWidths))
func describe(_ summary: SleepDiary.Summary?) -> String {
    guard let summary else { return "–" }
    return "n = \(summary.nights), abs. \(Int(summary.meanAbsolute.rounded())) min, Mittel \(signed(summary.mean)) min"
}
for (method, name) in methods.enumerated() {
    print(row([name, describe(SleepDiary.Summary(minutes: asleepDeviations[method])),
               describe(SleepDiary.Summary(minutes: awakeDeviations[method]))], summaryWidths))
}

print("")
print("## Notierte Zeiten ohne Armband gegen Lücken in den Daten")
let offWrist = diary.flatMap(\.offWrist)
if offWrist.isEmpty { print("keine notiert") }
for off in offWrist {
    let gap = SleepDiary.gapMinutes(in: off.interval, worn: worn)
    let total = off.interval.duration / 60
    let note = off.note.isEmpty ? "" : " \(off.note)"
    print("\(day(off.interval.start)) \(span(off.interval))\(note): \(Int(gap.rounded())) von \(Int(total.rounded())) min ohne Daten (\(number(gap / total * 100, 0)) %)")
}

print("")
print("## Lücken über 5 min ohne Notiz (vom Einschlafen bis Mitternacht des notierten Morgens)")
let unnoted = SleepDiary.unnotedGaps(worn: worn, entries: diary, calendar: calendar)
if unnoted.isEmpty { print("keine") }
for gap in unnoted {
    print("\(day(gap.start)) \(clock(gap.start)), \(minutes(gap.duration))")
}
