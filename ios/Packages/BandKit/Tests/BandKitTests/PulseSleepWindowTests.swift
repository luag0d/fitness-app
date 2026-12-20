import Foundation
import Testing
@testable import BandKit

@Suite("Gegenprobe über den Puls")
struct PulseSleepWindowTests {
    let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return calendar
    }()

    /// Awake alternates 66 and 80 (spread above 6), asleep runs through 48 to 52 (spread
    /// below 6), restless alternates 40 and 60 (low, but spread above 6).
    enum Phase { case awake, asleep, restless }

    /// Edges may lie this many minutes off.
    let tolerance = 5.0

    func date(_ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }

    /// Minutes between two times.
    func distance(_ first: Date, _ second: Date) -> Double {
        abs(first.timeIntervalSince(second)) / 60
    }

    /// One minute value per minute from `start` to `end`, awake unless a phase covers the minute.
    func pulse(from start: Date, to end: Date, _ phases: [(Date, Date, Phase)]) -> [HeartMinute] {
        var minutes: [HeartMinute] = []
        var time = start
        while time < end {
            let index = minutes.count
            let phase = phases.first { $0.0 <= time && time < $0.1 }?.2 ?? .awake
            let value: Double = switch phase {
            case .awake: index.isMultiple(of: 2) ? 66 : 80
            case .asleep: 48 + Double(index % 5)
            case .restless: index.isMultiple(of: 2) ? 40 : 60
            }
            minutes.append(HeartMinute(start: time, median: value, samples: 60))
            time = time.addingTimeInterval(60)
        }
        return minutes
    }

    /// The day from 9.12.2026 15:00 to 10.12.2026 15:00 with data in every minute.
    func detect(_ phases: [(Date, Date, Phase)]) -> DateInterval? {
        PulseSleepWindow.detect(minutes: pulse(from: date(12, 9, 15), to: date(12, 10, 15), phases),
                                morning: date(12, 10, 0), calendar: calendar)
    }

    @Test("Niedriger Puls von 23:30 bis 07:00 ergibt das Fenster auf wenige Minuten genau")
    func quietNight() throws {
        let window = try #require(detect([(date(12, 9, 23, 30), date(12, 10, 7), .asleep)]))
        #expect(distance(window.start, date(12, 9, 23, 30)) <= tolerance)
        #expect(distance(window.end, date(12, 10, 7)) <= tolerance)
    }

    @Test("Unter 12 Stunden Minutenwerten gibt es kein Fenster")
    func tooFewMinutes() {
        let twelveHours = pulse(from: date(12, 9, 15), to: date(12, 10, 3),
                                [(date(12, 9, 23, 30), date(12, 10, 3), .asleep)])
        #expect(twelveHours.count == 720)
        #expect(PulseSleepWindow.detect(minutes: twelveHours, morning: date(12, 10, 0), calendar: calendar) != nil)
        #expect(PulseSleepWindow.detect(minutes: Array(twelveHours.dropFirst()), morning: date(12, 10, 0),
                                        calendar: calendar) == nil)
    }

    @Test("Blöcke unter 20 Minuten fallen weg")
    func shortBlocks() throws {
        #expect(detect([(date(12, 9, 17), date(12, 9, 17, 15), .asleep)]) == nil)
        let window = try #require(detect([(date(12, 9, 17), date(12, 9, 17, 25), .asleep)]))
        #expect(distance(window.start, date(12, 9, 17)) <= tolerance)
        #expect(distance(window.end, date(12, 9, 17, 25)) <= tolerance)
    }

    @Test("Lücken bis 90 Minuten werden überbrückt, längere nicht")
    func gaps() throws {
        let bridged = try #require(detect([
            (date(12, 9, 23, 30), date(12, 10, 2), .asleep),
            (date(12, 10, 3), date(12, 10, 7), .asleep),
        ]))
        #expect(distance(bridged.start, date(12, 9, 23, 30)) <= tolerance)
        #expect(distance(bridged.end, date(12, 10, 7)) <= tolerance)

        // 100 minutes awake: the longer part after the gap is the window.
        let split = try #require(detect([
            (date(12, 9, 23, 30), date(12, 10, 1), .asleep),
            (date(12, 10, 2, 40), date(12, 10, 7), .asleep),
        ]))
        #expect(distance(split.start, date(12, 10, 2, 40)) <= tolerance)
        #expect(distance(split.end, date(12, 10, 7)) <= tolerance)
    }

    @Test("Mit mehr als 90 Minuten Wach in den 4 Stunden davor schließt ein Block nicht an")
    func wakeBeforeBlock() throws {
        // Both gaps are 60 minutes. Before the last block, 01:00 to 05:00 hold 120 minutes awake.
        let window = try #require(detect([
            (date(12, 9, 23, 30), date(12, 10, 1, 30), .asleep),
            (date(12, 10, 2, 30), date(12, 10, 4), .asleep),
            (date(12, 10, 5), date(12, 10, 7), .asleep),
        ]))
        #expect(distance(window.start, date(12, 9, 23, 30)) <= tolerance)
        #expect(distance(window.end, date(12, 10, 4)) <= tolerance)
    }

    @Test("Unruhiger Puls an den Rändern schärft Einschlafen und Aufwachen nach")
    func sharpenEdges() throws {
        // The pulse is low from 23:30 to 07:00, so the provisional window covers that span.
        let window = try #require(detect([
            (date(12, 9, 23, 30), date(12, 10, 0, 10), .restless),
            (date(12, 10, 0, 10), date(12, 10, 6, 20), .asleep),
            (date(12, 10, 6, 20), date(12, 10, 7), .restless),
        ]))
        #expect(distance(window.start, date(12, 10, 0, 10)) <= tolerance)
        #expect(distance(window.end, date(12, 10, 6, 20)) <= tolerance)
    }

    @Test("Bei der Zeitumstellung hat der Tag 23 oder 25 Stunden")
    func daylightSaving() throws {
        for (month, day) in [(3, 29), (10, 25)] {
            let night = [(date(month, day - 1, 23, 30), date(month, day, 7), Phase.asleep)]
            let minutes = pulse(from: date(month, day - 1, 15), to: date(month, day, 15), night)
            #expect(minutes.count == (month == 3 ? 23 : 25) * 60)
            let window = try #require(PulseSleepWindow.detect(minutes: minutes, morning: date(month, day, 0),
                                                              calendar: calendar))
            #expect(distance(window.start, date(month, day - 1, 23, 30)) <= tolerance)
            #expect(distance(window.end, date(month, day, 7)) <= tolerance)
        }

        // In autumn the 25th hour still belongs to the day.
        let nap = pulse(from: date(10, 24, 15), to: date(10, 25, 15),
                        [(date(10, 25, 14, 10), date(10, 25, 14, 55), .asleep)])
        let window = try #require(PulseSleepWindow.detect(minutes: nap, morning: date(10, 25, 0),
                                                          calendar: calendar))
        #expect(distance(window.start, date(10, 25, 14, 10)) <= tolerance)
        #expect(distance(window.end, date(10, 25, 14, 55)) <= tolerance)
    }
}
