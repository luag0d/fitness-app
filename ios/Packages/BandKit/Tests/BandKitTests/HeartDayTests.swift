import Foundation
import Testing
@testable import BandKit

@Suite("Puls des Tages")
struct HeartDayTests {
    let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return calendar
    }()

    /// 10.12.2026 00:00 in Berlin.
    var dayStart: Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 10))!
    }

    func samples(minute: Int, count: Int, values: [UInt8]) -> [HeartSample] {
        let base = UInt32(Int(dayStart.timeIntervalSince1970) + minute * 60)
        return (0..<count).map { HeartSample(unix: base + UInt32($0), heartRate: values[$0 % values.count]) }
    }

    @Test("Minutenwert ist der Median, erst ab 20 Sekunden")
    func minuteMedian() {
        let enough = samples(minute: 0, count: 20, values: [60, 62, 200, 61])
        let tooFew = samples(minute: 1, count: 19, values: [70])
        let minutes = HeartDay.minutes(enough + tooFew)
        #expect(minutes.count == 1)
        #expect(minutes[0].median == 61.5)
        #expect(minutes[0].samples == 20)
        #expect(HeartDay.median([5, 1, 3]) == 3)
    }

    @Test("Tief, Mittel, Hoch und Stunden aus Minutenwerten")
    func summary() {
        let night = samples(minute: 2 * 60, count: 60, values: [50])
        let morning = samples(minute: 8 * 60 + 5, count: 60, values: [70])
        let morning2 = samples(minute: 8 * 60 + 6, count: 60, values: [90])
        let summary = HeartDay.summary(samples: night + morning + morning2, dayStart: dayStart, calendar: calendar)
        #expect(summary.hours.count == 24)
        #expect(summary.hours[2].mean == 50)
        #expect(summary.hours[8].mean == 80)
        #expect(summary.hours[9].mean == nil)
        #expect(summary.low == 50)
        #expect(summary.high == 90)
        #expect(summary.mean == 70)
        #expect(summary.minutes == 3)
        #expect(summary.latest?.median == 90)
    }

    @Test("Tief und Hoch je Stunde aus Minutenwerten, eine kurze Spitze bleibt sichtbar")
    func hourRange() {
        // 40 calm minutes and a run of 20 minutes in the same hour: the mean stays low,
        // the high of the hour shows the run.
        let calm = (0..<40).flatMap { samples(minute: 14 * 60 + $0, count: 60, values: [70]) }
        let run = (40..<60).flatMap { samples(minute: 14 * 60 + $0, count: 60, values: [128]) }
        let single = samples(minute: 16 * 60 + 30, count: 30, values: [65])
        let summary = HeartDay.summary(samples: calm + run + single, dayStart: dayStart, calendar: calendar)
        let afternoon = summary.hours[14]
        #expect(afternoon.mean.map { ($0 * 100).rounded() / 100 } == 89.33)
        #expect(afternoon.low == 70)
        #expect(afternoon.high == 128)
        #expect(summary.high == 128)
        #expect(summary.hours[16].low == 65)
        #expect(summary.hours[16].high == 65)
        #expect(summary.hours[15].low == nil)
        #expect(summary.hours[15].high == nil)
    }

    @Test("Werte außerhalb des Tages zählen nicht")
    func dayBounds() {
        let yesterday = samples(minute: -10, count: 60, values: [100])
        let tomorrow = samples(minute: 24 * 60 + 1, count: 60, values: [100])
        let summary = HeartDay.summary(samples: yesterday + tomorrow, dayStart: dayStart, calendar: calendar)
        #expect(summary.minutes == 0)
        #expect(summary.low == nil)
        #expect(summary.latest == nil)
        #expect(summary.hours.allSatisfy { $0.mean == nil && $0.low == nil && $0.high == nil })
    }

    @Test("Am Tag der Zeitumstellung hat der Tag 23 oder 25 Stunden")
    func daylightSaving() {
        let spring = calendar.date(from: DateComponents(year: 2026, month: 3, day: 29))!
        let autumn = calendar.date(from: DateComponents(year: 2026, month: 10, day: 25))!
        #expect(HeartDay.summary(samples: [], dayStart: spring, calendar: calendar).hours.count == 23)
        #expect(HeartDay.summary(samples: [], dayStart: autumn, calendar: calendar).hours.count == 25)
    }

    @Test("Jetzt nur, wenn der letzte Minutenwert höchstens 15 Minuten alt ist")
    func current() {
        let summary = HeartDay.summary(samples: samples(minute: 600, count: 30, values: [65]),
                                       dayStart: dayStart, calendar: calendar)
        let minuteStart = dayStart.addingTimeInterval(600 * 60)
        #expect(summary.isCurrent(at: minuteStart.addingTimeInterval(15 * 60)))
        #expect(!summary.isCurrent(at: minuteStart.addingTimeInterval(15 * 60 + 1)))
    }
}
