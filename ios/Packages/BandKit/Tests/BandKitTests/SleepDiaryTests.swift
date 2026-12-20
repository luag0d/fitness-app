import Foundation
import Testing
@testable import BandKit

@Suite("Notizen für den Schlaf-Check")
struct SleepDiaryTests {
    let calendar = SleepDetectionTests.calendar

    func date(_ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }

    func parse(_ text: String) -> (entries: [SleepDiaryEntry], problems: [SleepDiary.Problem]) {
        SleepDiary.parse(text, calendar: calendar)
    }

    @Test("Eingeschlafen ab 12 Uhr am Vorabend, sonst am Morgen; Kopfzeile, Kommentare und Leerzeilen")
    func evening() {
        let (entries, problems) = parse("""
            Datum;eingeschlafen;aufgewacht;ohne Armband
            # erste Woche
            2026-12-10;23:15;06:50
             2026-12-11 ; 0:40 ; 07:05 ;

            2026-12-12;12:00;11:59;;
            """)
        #expect(problems.isEmpty)
        #expect(entries.map(\.line) == [3, 4, 6])
        #expect(entries.map(\.morning) == [date(12, 10), date(12, 11), date(12, 12)])
        #expect(entries.map(\.asleep) == [date(12, 9, 23, 15), date(12, 11, 0, 40), date(12, 11, 12)])
        #expect(entries.map(\.awake) == [date(12, 10, 6, 50), date(12, 11, 7, 5), date(12, 12, 11, 59)])
        #expect(entries.allSatisfy { $0.offWrist.isEmpty })
    }

    @Test("Ohne Kopfzeile, mit BOM und Windows-Zeilenenden, sortiert nach Datum")
    func windowsFile() {
        let (entries, problems) = parse("\u{FEFF}2026-12-11;23:00;07:00\r\n2026-12-10;22:30;06:00\r\n")
        #expect(problems.isEmpty)
        #expect(entries.map(\.line) == [2, 1])
        #expect(entries.map(\.morning) == [date(12, 10), date(12, 11)])
    }

    @Test("Ablegezeiten mit Text, mit Leerzeichen und über Mitternacht")
    func offWrist() throws {
        let (entries, problems) = parse(
            "2026-12-10;23:15;06:50;07:00-07:20 Dusche, 18:30 - 19:45 Laden am Schreibtisch,23:30–00:15")
        #expect(problems.isEmpty)
        let entry = try #require(entries.first)
        #expect(entry.offWrist == [
            .init(interval: DateInterval(start: date(12, 10, 7), end: date(12, 10, 7, 20)), note: "Dusche"),
            .init(interval: DateInterval(start: date(12, 10, 18, 30), end: date(12, 10, 19, 45)),
                  note: "Laden am Schreibtisch"),
            .init(interval: DateInterval(start: date(12, 10, 23, 30), end: date(12, 11, 0, 15)), note: ""),
        ])
    }

    @Test("Fehlerhafte Zeilen werden mit Nummer gemeldet und übersprungen")
    func problems() {
        let (entries, problems) = parse("""
            2026-12-10;23:15
            2026-13-01;23:00;07:00
            2026-02-30;23:00;07:00
            2026-12-11;23:00;7
            2026-12-12;05:00;04:00
            2026-12-13;23:00;07:00;07:00 Dusche
            2026-12-14;23:00;07:00;07:00-07:00
            2026-12-15;23:00;07:00;07:00-7:5 Dusche
            2026-12-16;23:00;07:00;x;y
            2026-12-17;23:00;07:00
            2026-12-17;23:30;07:00
            12/18/2026;23:00;07:00
            """)
        #expect(entries.map(\.line) == [10])
        #expect(problems.map(\.line) == [1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 12])
        #expect(problems.allSatisfy { !$0.message.isEmpty })
        #expect(problems[9].message == "Datum steht schon in Zeile 10")
    }

    @Test("Eine erste Zeile ohne Buchstaben im ersten Feld ist keine Kopfzeile, sondern ein Fehler")
    func brokenFirstLine() {
        for first in [";23:30;06:50", ";;;", "-"] {
            let (entries, problems) = parse(first + "\n2026-12-17;23:00;07:00")
            #expect(entries.map(\.line) == [2])
            #expect(problems.map(\.line) == [1])
        }
    }

    @Test("Abweichung erkannt minus notiert, mit Vorzeichen; Mittel absolut und mit Vorzeichen")
    func deviations() throws {
        let entry = try #require(parse("2026-12-10;23:15;06:50").entries.first)
        let window = DateInterval(start: date(12, 9, 23, 5), end: date(12, 10, 7, 20))
        #expect(SleepDiary.deviation(of: window, from: entry) == .init(asleepMinutes: -10, awakeMinutes: 30))

        let summary = try #require(SleepDiary.Summary(minutes: [-10, 30, 5]))
        #expect(summary.nights == 3)
        #expect(summary.meanAbsolute == 15)
        #expect(abs(summary.mean - 25.0 / 3) < 1e-12)
        #expect(SleepDiary.Summary(minutes: []) == nil)
    }

    @Test("Ablegezeiten gegen Lücken, Lücken über 5 min ohne Notiz nur an notierten Tagen")
    func gaps() throws {
        let entries = parse("2026-12-10;23:00;07:00;07:00-07:20 Dusche, 12:00-12:30 Laden").entries
        func span(_ start: Date, _ end: Date) -> DateInterval { DateInterval(start: start, end: end) }
        let worn = [
            span(date(12, 9, 22), date(12, 10, 7, 5)),
            span(date(12, 10, 7, 18), date(12, 10, 10)),
            span(date(12, 10, 10, 10), date(12, 10, 11)),
            span(date(12, 10, 11, 2), date(12, 10, 12, 10)),
            span(date(12, 10, 13), date(12, 10, 16)),
            span(date(12, 12, 8), date(12, 12, 9)),
            span(date(12, 12, 10), date(12, 12, 11)),
        ]
        let offWrist = try #require(entries.first?.offWrist)
        #expect(SleepDiary.gapMinutes(in: offWrist[0].interval, worn: worn) == 13)
        #expect(SleepDiary.gapMinutes(in: offWrist[1].interval, worn: worn) == 20)
        // Not listed: 07:05 and 12:10 touch a noted time, 11:00 is too short, 12.12. has no notes.
        #expect(SleepDiary.unnotedGaps(worn: worn, entries: entries, calendar: calendar) == [
            span(date(12, 10, 10), date(12, 10, 10, 10)),
            span(date(12, 10, 16), date(12, 12, 8)),
        ])
        #expect(SleepDiary.unnotedGaps(worn: worn, entries: [], calendar: calendar).isEmpty)
    }
}
