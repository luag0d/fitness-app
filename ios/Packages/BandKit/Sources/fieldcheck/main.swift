// Feld-Check der Rohdaten (docs/feldcheck.md): liest einen Export der App und gibt nur
// Zusammenfassungen aus, keine einzelnen Messwerte. Aufruf über scripts/feldcheck.sh,
// die Exportdatei liegt außerhalb des Repos.

import BandKit
import Foundation

let arguments = CommandLine.arguments
guard arguments.count == 2 else {
    print("Aufruf: fieldcheck <export.ndjson.gz>")
    exit(2)
}

let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: ProcessInfo.processInfo.environment["FELDCHECK_TZ"] ?? "Europe/Berlin") ?? .current
    return calendar
}()

struct Record {
    let unix: UInt32
    let heartRate: UInt8
    let version: UInt8
    let rr: [UInt16]
    let bytes: [UInt8]
    let hour: Int
}

// MARK: - Einlesen

var notifications = 0
var records: [Record] = []
var reader = RecordReader()
do {
    try Exporter.forEachNotification(in: URL(fileURLWithPath: arguments[1])) { stored in
        notifications += 1
        for record in reader.push(stored) {
            records.append(Record(unix: record.unix, heartRate: record.heartRate, version: record.version,
                                  rr: record.rrIntervals, bytes: record.bytes,
                                  hour: calendar.component(.hour, from: record.date)))
        }
    }
} catch {
    print("Export lässt sich nicht lesen: \(error)")
    exit(1)
}
let frameStats = reader.finish()

// MARK: - Hilfen

func percent(_ part: Int, _ whole: Int) -> String {
    whole == 0 ? "–" : String(format: "%.1f %%", Double(part) / Double(whole) * 100)
}

func quantile(_ sorted: [Double], _ q: Double) -> Double {
    guard !sorted.isEmpty else { return .nan }
    let position = q * Double(sorted.count - 1)
    let lower = Int(position)
    let upper = min(lower + 1, sorted.count - 1)
    return sorted[lower] + (sorted[upper] - sorted[lower]) * (position - Double(lower))
}

func number(_ value: Double, _ digits: Int = 1) -> String {
    value.isFinite ? String(format: "%.\(digits)f", value) : "–"
}

func histogram<T: Hashable & Comparable>(_ values: [T], limit: Int = 12) -> String {
    var counts: [T: Int] = [:]
    for value in values { counts[value, default: 0] += 1 }
    let top = counts.sorted { $0.value > $1.value }.prefix(limit).sorted { $0.key < $1.key }
    var text = top.map { "\($0.key): \(percent($0.value, values.count))" }.joined(separator: ", ")
    if counts.count > limit { text += " (und \(counts.count - limit) weitere Werte)" }
    return text
}

func float32(_ bytes: [UInt8], _ offset: Int) -> Float {
    Float(bitPattern: UInt32(bytes[offset]) | UInt32(bytes[offset + 1]) << 8
        | UInt32(bytes[offset + 2]) << 16 | UInt32(bytes[offset + 3]) << 24)
}

func int16(_ bytes: [UInt8], _ offset: Int) -> Int16 {
    Int16(bitPattern: UInt16(bytes[offset]) | UInt16(bytes[offset + 1]) << 8)
}

func dayText(_ unix: UInt32) -> String {
    let date = Date(timeIntervalSince1970: TimeInterval(unix))
    let parts = calendar.dateComponents([.day, .month, .hour, .minute], from: date)
    return String(format: "%02d.%02d. %02d:%02d", parts.day ?? 0, parts.month ?? 0, parts.hour ?? 0, parts.minute ?? 0)
}

let isNight: (Record) -> Bool = { $0.hour < 5 && $0.heartRate > 0 }
let isDay: (Record) -> Bool = { $0.hour >= 10 && $0.hour < 20 && $0.heartRate > 0 }

// MARK: - 1. Überblick

print("# Feld-Check der Rohdaten")
print("Zeitzone: \(calendar.timeZone.identifier). Nacht = 0 bis 5 Uhr, Tag = 10 bis 20 Uhr, jeweils mit Puls > 0.")
print("")
print("## 1. Überblick")
print("Pakete im Export: \(notifications)")
print("Frames: \(frameStats.frames), CRC-Fehler: \(frameStats.crcErrors), verworfene Bytes: \(frameStats.droppedBytes)")
print("Datensätze (Typ 47): \(records.count)")
guard !records.isEmpty else {
    print("Keine Datensätze, Ende.")
    exit(0)
}
print("Formatversionen: \(histogram(records.map(\.version)))")
print("Frame-Längen: \(histogram(records.map(\.bytes.count)))")

var byUnix: [UInt32: [UInt8]] = [:]
var duplicates = 0
var identicalDuplicates = 0
for record in records {
    if let earlier = byUnix[record.unix] {
        duplicates += 1
        if earlier == record.bytes { identicalDuplicates += 1 }
    } else {
        byUnix[record.unix] = record.bytes
    }
}
let times = byUnix.keys.sorted()
print("Verschiedene Zeitstempel: \(times.count), doppelt: \(duplicates) (davon bytegleich: \(identicalDuplicates))")
print("Zeitraum: \(dayText(times.first!)) bis \(dayText(times.last!)), \(number(Double(times.last! - times.first!) / 3600)) h")

// MARK: - 2. Lücken

print("")
print("## 2. Lücken (Abstand aufeinanderfolgender Zeitstempel)")
var steps: [UInt32: Int] = [:]
var gapBuckets = [0, 0, 0, 0]
var gapSeconds: UInt32 = 0
var longest: (start: UInt32, length: UInt32) = (0, 0)
for (previous, next) in zip(times, times.dropFirst()) {
    let step = next - previous
    if step <= 5 { steps[step, default: 0] += 1; continue }
    gapSeconds += step
    if step > longest.length { longest = (previous, step) }
    switch step {
    case ..<60: gapBuckets[0] += 1
    case ..<600: gapBuckets[1] += 1
    case ..<3600: gapBuckets[2] += 1
    default: gapBuckets[3] += 1
    }
}
print("Abstände bis 5 s: " + steps.sorted { $0.key < $1.key }.map { "\($0.key) s: \($0.value)" }.joined(separator: ", "))
print("Lücken über 5 s: 6–59 s: \(gapBuckets[0]), 1–10 min: \(gapBuckets[1]), 10–60 min: \(gapBuckets[2]), über 1 h: \(gapBuckets[3])")
print("Summe der Lücken: \(number(Double(gapSeconds) / 3600)) h, längste: \(number(Double(longest.length) / 60)) min ab \(dayText(longest.start))")

// MARK: - 3. Puls

print("")
print("## 3. Puls (Offset 21)")
let zeroHeart = records.filter { $0.heartRate == 0 }.count
let heart = records.filter { $0.heartRate > 0 }.map { Double($0.heartRate) }.sorted()
print("Puls 0: \(percent(zeroHeart, records.count))")
print("Puls > 0: Minimum \(number(heart.first ?? .nan, 0)), 1 % \(number(quantile(heart, 0.01), 0)), 5 % \(number(quantile(heart, 0.05), 0)), Median \(number(quantile(heart, 0.5), 0)), 95 % \(number(quantile(heart, 0.95), 0)), 99 % \(number(quantile(heart, 0.99), 0)), Maximum \(number(heart.last ?? .nan, 0))")
let nightHeart = records.filter(isNight).map { Double($0.heartRate) }.sorted()
let dayHeart = records.filter(isDay).map { Double($0.heartRate) }.sorted()
print("Median nachts: \(number(quantile(nightHeart, 0.5), 0)) (\(nightHeart.count) Datensätze), tagsüber: \(number(quantile(dayHeart, 0.5), 0)) (\(dayHeart.count) Datensätze)")

// MARK: - 4. RR-Intervalle

print("")
print("## 4. RR-Intervalle (Anzahl an 22, Werte u16 ab 23)")
print("Anzahl pro Datensatz: \(histogram(records.map(\.rr.count)))")
let allIntervals = records.flatMap(\.rr)
let outside = allIntervals.filter { $0 < 300 || $0 > 2000 }.count
print("Intervalle gesamt: \(allIntervals.count), außerhalb 300 bis 2000 ms: \(percent(outside, allIntervals.count))")
let sortedIntervals = allIntervals.map(Double.init).sorted()
print("Intervalle: 1 % \(number(quantile(sortedIntervals, 0.01), 0)), Median \(number(quantile(sortedIntervals, 0.5), 0)), 99 % \(number(quantile(sortedIntervals, 0.99), 0)) ms")
var differences: [Double] = []
var heartWithoutRR = 0
var heartWithRR = 0
var sums: [Double] = []
for record in records where record.heartRate > 0 {
    let valid = record.rr.filter { $0 >= 300 && $0 <= 2000 }
    guard !valid.isEmpty else { heartWithoutRR += 1; continue }
    heartWithRR += 1
    let mean = Double(valid.reduce(0) { $0 + Int($1) }) / Double(valid.count)
    differences.append(abs(60000 / mean - Double(record.heartRate)))
    sums.append(Double(record.rr.reduce(0) { $0 + Int($1) }))
}
differences.sort()
sums.sort()
print("Puls > 0 ohne gültiges RR: \(percent(heartWithoutRR, heartWithoutRR + heartWithRR))")
print("60000 ÷ mittleres RR gegen Puls: höchstens 5 daneben \(percent(differences.filter { $0 <= 5 }.count, differences.count)), höchstens 10 daneben \(percent(differences.filter { $0 <= 10 }.count, differences.count)), Median der Abweichung \(number(quantile(differences, 0.5)))")
print("Summe der RR je Datensatz: Median \(number(quantile(sums, 0.5), 0)) ms, 5 % \(number(quantile(sums, 0.05), 0)), 95 % \(number(quantile(sums, 0.95), 0))")
var repeatedFirst = 0
var comparable = 0
let ordered = records.sorted { $0.unix < $1.unix }
for (previous, next) in zip(ordered, ordered.dropFirst()) where next.unix == previous.unix + 1 {
    guard let last = previous.rr.last, let first = next.rr.first else { continue }
    comparable += 1
    if last == first { repeatedFirst += 1 }
}
print("Erstes RR gleich letztem RR der Sekunde davor: \(percent(repeatedFirst, comparable)) (Hinweis auf Überlappung)")

// MARK: - 5. Lage

print("")
print("## 5. Lage (Kandidat ab Offset 40)")
let minimumLength = records.map(\.bytes.count).min() ?? 0
let night = records.filter(isNight)
let day = records.filter(isDay)
let worn = records.filter { $0.heartRate > 0 }

struct TripleSummary {
    let finite: String
    let median: Double
    /// Interquartile range of the magnitude divided by its median: small for gravity.
    let relativeSpread: Double
    /// Largest interquartile range of a single axis divided by the median magnitude:
    /// large when the orientation of the band changes.
    let axisSpread: Double
}

func summarize(_ subset: [Record], offset: Int, asFloat: Bool) -> TripleSummary {
    var magnitudes: [Double] = []
    var axes: [[Double]] = [[], [], []]
    var finite = 0
    for record in subset {
        let components: [Double]
        if asFloat {
            components = [0, 4, 8].map { Double(float32(record.bytes, offset + $0)) }
        } else {
            components = [0, 2, 4].map { Double(int16(record.bytes, offset + $0)) }
        }
        guard components.allSatisfy(\.isFinite), components.allSatisfy({ abs($0) < 1e6 }) else { continue }
        finite += 1
        for index in 0..<3 { axes[index].append(components[index]) }
        magnitudes.append((components.map { $0 * $0 }.reduce(0, +)).squareRoot())
    }
    magnitudes.sort()
    let median = quantile(magnitudes, 0.5)
    let spread = (quantile(magnitudes, 0.75) - quantile(magnitudes, 0.25)) / median
    let axisSpread = axes.map { axis -> Double in
        let sorted = axis.sorted()
        return (quantile(sorted, 0.75) - quantile(sorted, 0.25)) / median
    }.max() ?? .nan
    return TripleSummary(finite: percent(finite, subset.count), median: median, relativeSpread: spread,
                         axisSpread: axisSpread)
}

for (label, asFloat) in [("3 × float32 an 40, 44, 48", true), ("3 × int16 an 40, 42, 44", false)] {
    guard minimumLength >= 40 + 12 + 4 else { break }
    let n = summarize(night, offset: 40, asFloat: asFloat)
    let d = summarize(day, offset: 40, asFloat: asFloat)
    print("\(label): plausibel nachts \(n.finite), Betrag nachts Median \(number(n.median, 3)), Streuung des Betrags \(number(n.relativeSpread, 3)), Streuung der Achsen \(number(n.axisSpread, 3)). Tagsüber Median \(number(d.median, 3)), Streuung des Betrags \(number(d.relativeSpread, 3)), der Achsen \(number(d.axisSpread, 3))")
}

print("Suche über alle Offsets (ganzer Zeitraum mit Puls > 0): Achsen ändern sich (Streuung über 0,1), Betrag möglichst konstant:")
for (label, asFloat, width) in [("float32", true, 12), ("int16", false, 6)] {
    var candidates: [(offset: Int, summary: TripleSummary)] = []
    if minimumLength - 4 - width > 24 {
        for offset in 24...(minimumLength - 4 - width) {
            let summary = summarize(worn, offset: offset, asFloat: asFloat)
            if summary.median > 0.01, summary.relativeSpread.isFinite, summary.axisSpread > 0.1 {
                candidates.append((offset, summary))
            }
        }
    }
    let best = candidates.sorted { $0.summary.relativeSpread < $1.summary.relativeSpread }.prefix(5)
    let text = best.map {
        "Offset \($0.offset) (Betrag \(number($0.summary.median, 3)), Streuung Betrag \(number($0.summary.relativeSpread, 3)), Achsen \(number($0.summary.axisSpread, 3)))"
    }
    print("  \(label): " + (text.isEmpty ? "kein Kandidat" : text.joined(separator: "; ")))
}

// MARK: - 6. Hautkontakt

print("")
print("## 6. Hautkontakt (Kandidat Offset 55)")
if minimumLength > 55 + 4 {
    let values = records.map { $0.bytes[55] }
    print("Werte: \(histogram(values))")
    var byValue: [UInt8: (total: Int, zero: Int, night: Int)] = [:]
    for record in records {
        var entry = byValue[record.bytes[55], default: (0, 0, 0)]
        entry.total += 1
        if record.heartRate == 0 { entry.zero += 1 }
        if record.hour < 5 { entry.night += 1 }
        byValue[record.bytes[55]] = entry
    }
    for (value, entry) in byValue.sorted(by: { $0.value.total > $1.value.total }).prefix(6) {
        print("  Wert \(value): \(entry.total) Datensätze, davon Puls 0: \(percent(entry.zero, entry.total)), zwischen 0 und 5 Uhr: \(percent(entry.night, entry.total))")
    }
}

// MARK: - 7. Bytekarte

print("")
print("## 7. Bytekarte (Offset: Zahl verschiedener Werte)")
var line = ""
for offset in 7..<(minimumLength - 4) {
    var seen = Set<UInt8>()
    for record in records {
        seen.insert(record.bytes[offset])
        if seen.count > 16 { break }
    }
    let text: String
    switch seen.count {
    case 1: text = "konst \(seen.first!)"
    case 2...4: text = "{\(seen.sorted().map(String.init).joined(separator: ","))}"
    case 5...16: text = "\(seen.count)"
    default: text = "viele"
    }
    line += String(format: "%3d: ", offset) + text.padding(toLength: 14, withPad: " ", startingAt: 0)
    if (offset - 6) % 4 == 0 {
        print(line)
        line = ""
    }
}
if !line.isEmpty { print(line) }
