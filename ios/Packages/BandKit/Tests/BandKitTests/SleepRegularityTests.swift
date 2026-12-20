import Foundation
import Testing
@testable import BandKit

@Suite("Regelmäßigkeit des Schlafs")
struct SleepRegularityTests {
    let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return calendar
    }()

    /// A time in December 2026.
    func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    /// Nights from 23:00 to 07:00, starting on the evenings of `days`.
    func nights(_ days: ClosedRange<Int>) -> [DateInterval] {
        days.map { DateInterval(start: at($0, 23), end: at($0 + 1, 7)) }
    }

    /// SRI over the calendar days `days`, worn throughout unless `worn` is given.
    func sri(_ sleep: [DateInterval], days: ClosedRange<Int>, worn: [DateInterval]? = nil) -> Double? {
        let from = at(days.lowerBound, 0)
        let to = at(days.upperBound + 1, 0)
        return SleepRegularity.sri(sleep: sleep, worn: worn ?? [DateInterval(start: from, end: to)],
                                   from: from, to: to, calendar: calendar)
    }

    @Test("Jeden Tag gleich ergibt 100")
    func identicalDays() {
        #expect(sri(nights(1...8), days: 2...8) == 100)
    }

    @Test("Eine Nacht 6 Stunden später senkt den SRI deutlich")
    func shiftedNight() throws {
        // The night of the 5th runs from 05:00 to 13:00 on the 6th. Of 6 × 1440 pairs differ:
        // 4./5. 60 (23 to 24 h), 5./6. 300 + 360 + 60, 6./7. 300 + 360, together 1440.
        let sleep = nights(1...4) + [DateInterval(start: at(6, 5), end: at(6, 13))] + nights(6...8)
        let value = try #require(sri(sleep, days: 2...8))
        #expect(abs(value - (-100 + 200 * Double(8640 - 1440) / 8640)) < 1e-9)
        #expect(abs(value - 66.67) < 0.01)
    }

    @Test("Tage mit mehr als 6 Stunden Lücke fallen ganz heraus")
    func incompleteDays() throws {
        // Days 2 to 10. On the 5th a nap from 08:00 to 10:00, and the band is off from 12:00.
        let sleep = nights(1...10) + [DateInterval(start: at(5, 8), end: at(5, 10))]
        func worn(offUntil end: Date) -> [DateInterval] {
            [DateInterval(start: at(2, 0), end: at(5, 12)), DateInterval(start: end, end: at(11, 0))]
        }
        // Off for 6 hours: the day stays. 8 × 1440 pairs minus 2 × 360 with the gap,
        // the nap differs from the 4th and the 6th in 2 × 120 pairs.
        let kept = try #require(sri(sleep, days: 2...10, worn: worn(offUntil: at(5, 18))))
        #expect(abs(kept - (-100 + 200 * Double(10_800 - 240) / 10_800)) < 1e-9)
        // Off for 6 hours and 1 minute: the whole 5th drops out, the nap with it.
        #expect(sri(sleep, days: 2...10, worn: worn(offUntil: at(5, 18, 1))) == 100)
    }

    @Test("Unter 120 Stunden gültiger Paare gibt es keinen SRI")
    func tooFewPairs() {
        // 6 days give exactly 5 × 24 hours of pairs.
        #expect(sri(nights(1...7), days: 2...7) == 100)
        let from = at(2, 0)
        let to = at(8, 0).addingTimeInterval(-60)
        #expect(SleepRegularity.sri(sleep: nights(1...7), worn: [DateInterval(start: from, end: to)],
                                    from: from, to: to, calendar: calendar) == nil)
    }

    @Test("Wachphasen unter 30 Minuten zwischen Schlaf zählen als Schlaf")
    func shortWake() throws {
        func sleep(wakeMinutes: Int) -> [DateInterval] {
            nights(1...3)
                + [DateInterval(start: at(4, 23), end: at(5, 3)),
                   DateInterval(start: at(5, 3, wakeMinutes), end: at(5, 7))]
                + nights(5...8)
        }
        #expect(sri(sleep(wakeMinutes: 29), days: 2...8) == 100)
        // 30 minutes stay wake and differ from the 4th and the 6th.
        let value = try #require(sri(sleep(wakeMinutes: 30), days: 2...8))
        #expect(abs(value - (-100 + 200 * Double(8640 - 60) / 8640)) < 1e-9)
    }

    @Test("Streuung der Einschlafzeit über Mitternacht")
    func onsetSpread() throws {
        // 23:40, 00:20, 23:50, 00:10 and 00:00 lie 700, 740, 710, 730 and 720 min after noon.
        // Mean 720, squares 400 + 400 + 100 + 100 + 0 = 1000, 1000 / 4 = 250, √250 ≈ 15.811 min.
        let onsets = [at(2, 23, 40), at(4, 0, 20), at(4, 23, 50), at(6, 0, 10), at(7, 0)]
        let spread = try #require(SleepRegularity.onsetSpreadMinutes(onsets: onsets, calendar: calendar))
        #expect(abs(spread - 15.811) < 0.001)
    }

    @Test("Unter 5 Nächten gibt es keine Streuung")
    func onsetSpreadTooFewNights() {
        let onsets = [at(2, 23, 40), at(4, 0, 20), at(4, 23, 50), at(6, 0, 10)]
        #expect(SleepRegularity.onsetSpreadMinutes(onsets: onsets, calendar: calendar) == nil)
    }
}
