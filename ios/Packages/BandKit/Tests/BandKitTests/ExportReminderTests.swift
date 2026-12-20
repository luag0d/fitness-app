import Foundation
import Testing
@testable import BandKit

@Suite("Erinnerung an den Export")
struct ExportReminderTests {
    let now = Date(timeIntervalSince1970: 1_796_900_000)

    func daysAgo(_ days: Double) -> Date { now.addingTimeInterval(-days * 86_400) }

    func due(_ lastExportAt: Date?) -> Bool { ExportReminder.isDue(lastExportAt: lastExportAt, now: now) }

    @Test("Ohne bisherigen Export ist er fällig")
    func noExport() {
        #expect(due(nil))
    }

    @Test("Nach 6 Tagen noch nicht fällig")
    func sixDays() {
        #expect(!due(daysAgo(6)))
    }

    @Test("Nach genau 7 Tagen fällig")
    func exactlySevenDays() {
        #expect(due(daysAgo(7)))
    }

    @Test("Nach 8 Tagen fällig")
    func eightDays() {
        #expect(due(daysAgo(8)))
    }

    @Test("Ein Export in der Zukunft gilt als fällig, etwa nach verstellter Uhr")
    func future() {
        #expect(due(now.addingTimeInterval(3_600)))
    }
}
