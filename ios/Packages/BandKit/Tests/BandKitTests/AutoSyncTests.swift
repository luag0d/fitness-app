import Foundation
import Testing
@testable import BandKit

@Suite("Regeln für den automatischen Sync")
struct AutoSyncTests {
    let policy = AutoSyncPolicy.standard
    let now = Date(timeIntervalSince1970: 1_796_900_000)

    func minutesAgo(_ minutes: Double) -> Date { now.addingTimeInterval(-minutes * 60) }

    func due(_ trigger: SyncTrigger, completed: Date?, attempt: Date? = nil,
             ready: Bool = true, downloading: Bool = false) -> Bool {
        policy.shouldSync(trigger, now: now, lastCompletedAt: completed, lastAttemptAt: attempt ?? completed,
                          isReady: ready, isDownloading: downloading)
    }

    @Test("Nach dem Verbinden und von Hand wird immer geladen")
    func connectedAndManualAlwaysSync() {
        #expect(due(.connected, completed: minutesAgo(1)))
        #expect(due(.manual, completed: minutesAgo(1)))
    }

    @Test("Ohne bereite Sitzung oder während eines Downloads startet nichts")
    func notReadyOrBusy() {
        for trigger in SyncTrigger.allCases {
            #expect(!due(trigger, completed: nil, ready: false))
            #expect(!due(trigger, completed: nil, downloading: true))
        }
    }

    @Test("Im Vordergrund nach 5 Minuten")
    func foregroundInterval() {
        #expect(!due(.foreground, completed: minutesAgo(4)))
        #expect(due(.foreground, completed: minutesAgo(5)))
        #expect(due(.foreground, completed: nil))
    }

    @Test("Im Hintergrund nach 15 Minuten")
    func backgroundInterval() {
        for trigger in [SyncTrigger.bandActivity, .backgroundRefresh] {
            #expect(!due(trigger, completed: minutesAgo(14)))
            #expect(due(trigger, completed: minutesAgo(15)))
            #expect(due(trigger, completed: nil))
        }
    }

    @Test("Ein gescheiterter Versuch wird frühestens nach 5 Minuten wiederholt")
    func retryAfterFailure() {
        #expect(!due(.bandActivity, completed: minutesAgo(120), attempt: minutesAgo(2)))
        #expect(due(.bandActivity, completed: minutesAgo(120), attempt: minutesAgo(5)))
        #expect(!due(.foreground, completed: minutesAgo(120), attempt: minutesAgo(2)))
    }

    @Test("Eine verstellte Uhr blockiert den Sync nicht")
    func futureTimestamps() {
        #expect(due(.bandActivity, completed: minutesAgo(-60)))
    }

    @Test("Wiederverbinden: sofort nach normaler Trennung, nach Fehlern immer länger")
    func reconnectBackoff() {
        #expect(policy.reconnectDelay(failuresInRow: 0) == .zero)
        #expect(policy.reconnectDelay(failuresInRow: 1) == .zero)
        #expect(policy.reconnectDelay(failuresInRow: 2) == .seconds(5))
        #expect(policy.reconnectDelay(failuresInRow: 3) == .seconds(30))
        #expect(policy.reconnectDelay(failuresInRow: 4) == .seconds(120))
        #expect(policy.reconnectDelay(failuresInRow: 5) == .seconds(300))
        #expect(policy.reconnectDelay(failuresInRow: 50) == .seconds(300))
    }
}
